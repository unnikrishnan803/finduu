from datetime import timedelta

from django.db.models import Count
from django.utils import timezone
from rest_framework import status, viewsets
from rest_framework.authtoken.models import Token
from rest_framework.authtoken.views import ObtainAuthToken
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.permissions import IsAdminUser, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from profiles.models import PersonProfile, ScanEvent
from profiles.serializers import PersonProfileSerializer
from profiles.services.face_embeddings import match_face_against_profiles


class LoginAPIView(ObtainAuthToken):
    """POST username + password → returns auth token.

    Flutter app usage::

        POST /api/auth/login/
        Content-Type: application/json
        {"username": "alice", "password": "secret"}

        → {"token": "abc123", "user_id": 1, "username": "alice"}

    Then send the token on every subsequent request::

        Authorization: Token abc123
    """

    permission_classes = []  # public — no auth needed to log in

    def post(self, request, *args, **kwargs):
        serializer = self.serializer_class(
            data=request.data, context={"request": request}
        )
        serializer.is_valid(raise_exception=True)
        user = serializer.validated_data["user"]
        token, _ = Token.objects.get_or_create(user=user)
        return Response(
            {
                "token": token.key,
                "user_id": user.pk,
                "username": user.username,
                "is_admin": user.is_staff,
            }
        )


class DashboardStatsAPIView(APIView):
    permission_classes = [IsAdminUser]

    def get(self, request):
        since = timezone.now() - timedelta(days=7)
        return Response(
            {
                "total_profiles": PersonProfile.objects.count(),
                "total_scans": ScanEvent.objects.count(),
                "new_profiles": PersonProfile.objects.filter(
                    created_at__gte=since,
                ).count(),
            }
        )


class PersonProfileViewSet(viewsets.ModelViewSet):
    queryset = PersonProfile.objects.all().prefetch_related("face_photos")
    serializer_class = PersonProfileSerializer
    permission_classes = [IsAdminUser]
    parser_classes = [MultiPartParser, FormParser, JSONParser]


class FaceSearchAPIView(APIView):
    permission_classes = [IsAuthenticated]
    parser_classes = [MultiPartParser, FormParser]

    def post(self, request):
        uploaded_image = request.FILES.get("image")
        if uploaded_image is None:
            return Response(
                {"detail": "Upload a face image using the 'image' field."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        try:
            profile, confidence = match_face_against_profiles(uploaded_image)
        except ValueError as exc:
            # Quality gate failed (no face, multiple faces, blurry, etc.).
            # Record the failed scan but do NOT store a matched_profile.
            ScanEvent.objects.create(
                matched_profile=None,
                success=False,
                confidence=0,
                requester_identifier=str(request.user.pk),
            )
            return Response(
                {
                    "matched": False,
                    "quality_error": True,
                    "detail": str(exc),
                },
                status=status.HTTP_422_UNPROCESSABLE_ENTITY,
            )

        ScanEvent.objects.create(
            matched_profile=profile,
            success=profile is not None,
            confidence=confidence,
            requester_identifier=str(request.user.pk),
        )

        if profile is None:
            return Response({"matched": False, "profile": None, "confidence": 0})

        return Response(
            {
                "matched": True,
                "confidence": confidence,
                "profile": PersonProfileSerializer(profile, context={"request": request}).data,
            }
        )


class AnalyticsAPIView(APIView):
    permission_classes = [IsAdminUser]

    def get(self, request):
        total_scans = ScanEvent.objects.count()
        successful_scans = ScanEvent.objects.filter(success=True).count()
        success_rate = round((successful_scans / total_scans) * 100, 2) if total_scans else 0
        recent_profiles = PersonProfile.objects.order_by("-created_at")[:5]
        scans_by_result = ScanEvent.objects.values("success").annotate(total=Count("id"))

        return Response(
            {
                "total_scans": total_scans,
                "recognition_success_rate": success_rate,
                "scans_by_result": list(scans_by_result),
                "recently_added_profiles": PersonProfileSerializer(
                    recent_profiles,
                    many=True,
                    context={"request": request},
                ).data,
            }
        )

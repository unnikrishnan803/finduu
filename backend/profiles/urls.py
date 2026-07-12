from django.urls import include, path
from rest_framework.routers import DefaultRouter

from profiles.views import (
    AnalyticsAPIView,
    DashboardStatsAPIView,
    FaceSearchAPIView,
    LoginAPIView,
    PersonProfileViewSet,
)

router = DefaultRouter()
router.register("profiles", PersonProfileViewSet, basename="profile")

urlpatterns = [
    # Auth
    path("auth/login/", LoginAPIView.as_view(), name="token-login"),
    # Scan & admin endpoints
    path("dashboard/", DashboardStatsAPIView.as_view(), name="dashboard-stats"),
    path("scan/", FaceSearchAPIView.as_view(), name="face-search"),
    path("analytics/", AnalyticsAPIView.as_view(), name="analytics"),
    path("", include(router.urls)),
]

from rest_framework import serializers

from profiles.models import FacePhoto, PersonProfile
from profiles.services.face_embeddings import enroll_profile_embeddings


class FacePhotoSerializer(serializers.ModelSerializer):
    class Meta:
        model = FacePhoto
        fields = ["id", "image", "created_at"]
        read_only_fields = ["id", "created_at"]


class PersonProfileSerializer(serializers.ModelSerializer):
    face_photos = FacePhotoSerializer(many=True, read_only=True)
    face_photo_uploads = serializers.ListField(
        child=serializers.ImageField(),
        write_only=True,
        required=False,
        allow_empty=True,
    )

    class Meta:
        model = PersonProfile
        fields = [
            "id",
            "name",
            "nickname",
            "bio",
            "organization",
            "role",
            "skills",
            "social_links",
            "profile_photo",
            "is_active",
            "is_searchable",
            "face_photos",
            "face_photo_uploads",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["id", "face_photos", "created_at", "updated_at"]

    def create(self, validated_data):
        uploads = validated_data.pop("face_photo_uploads", [])
        profile = PersonProfile.objects.create(**validated_data)
        self._save_face_photos(profile, uploads)
        return profile

    def update(self, instance, validated_data):
        uploads = validated_data.pop("face_photo_uploads", [])
        profile = super().update(instance, validated_data)
        self._save_face_photos(profile, uploads)
        return profile

    def _save_face_photos(self, profile: PersonProfile, uploads) -> None:
        for image in uploads:
            FacePhoto.objects.create(profile=profile, image=image)
        if uploads:
            # Re-enroll all photos (including newly added ones) so the
            # FaceEmbeddingVector table stays in sync.
            enroll_profile_embeddings(profile)


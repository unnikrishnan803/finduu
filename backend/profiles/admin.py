from django.contrib import admin, messages

from profiles.forms import PersonProfileAdminForm
from profiles.models import FaceEmbedding, FaceEmbeddingVector, FacePhoto, PersonProfile, ScanEvent
from profiles.services.face_embeddings import enroll_profile_embeddings

admin.site.site_header = "FindU Admin Panel"
admin.site.site_title = "FindU Admin"
admin.site.index_title = "Profile Management"


class FacePhotoInline(admin.TabularInline):
    model = FacePhoto
    extra = 5
    min_num = 0
    fields = ["image", "created_at"]
    readonly_fields = ["created_at"]


@admin.register(PersonProfile)
class PersonProfileAdmin(admin.ModelAdmin):
    form = PersonProfileAdminForm
    list_display = [
        "name",
        "nickname",
        "organization",
        "role",
        "face_photo_count",
        "is_searchable",
        "updated_at",
    ]
    list_filter = ["is_active", "is_searchable", "created_at"]
    search_fields = ["name", "nickname", "organization", "role"]
    inlines = [FacePhotoInline]
    actions = ["regenerate_embeddings"]
    readonly_fields = ["created_at", "updated_at"]
    fieldsets = [
        (
            "Profile",
            {
                "fields": [
                    "profile_photo",
                    "name",
                    "nickname",
                    "bio",
                    "organization",
                    "role",
                    "skills_text",
                    "social_links_text",
                ]
            },
        ),
        (
            "Visibility",
            {
                "fields": [
                    "is_active",
                    "is_searchable",
                ],
                "description": "Only active and searchable profiles can be found by face scan.",
            },
        ),
        (
            "Timestamps",
            {
                "fields": [
                    "created_at",
                    "updated_at",
                ]
            },
        ),
    ]

    @admin.display(description="face photos")
    def face_photo_count(self, profile: PersonProfile) -> int:
        return profile.face_photos.count()

    def save_related(self, request, form, formsets, change) -> None:
        super().save_related(request, form, formsets, change)
        profile = form.instance
        face_photo_count = profile.face_photos.count()
        if face_photo_count >= 1:
            enrolled = enroll_profile_embeddings(profile)
            if enrolled:
                messages.info(
                    request,
                    f"Face embeddings generated: {enrolled} photo(s) enrolled."
                    + (" (5–10 photos recommended for best accuracy)" if enrolled < 5 else ""),
                )
            else:
                messages.warning(
                    request,
                    "No usable face was detected in any of the uploaded photos. "
                    "Try photos with a clear, well-lit, forward-facing face.",
                )
        else:
            messages.warning(
                request,
                "Upload at least one face photo to enable face recognition for this profile.",
            )

    @admin.action(description="Regenerate face embeddings")
    def regenerate_embeddings(self, request, queryset) -> None:
        total_enrolled = 0
        profile_count = 0
        for profile in queryset:
            if profile.face_photos.count() >= 1:
                enrolled = enroll_profile_embeddings(profile)
                if enrolled:
                    total_enrolled += enrolled
                    profile_count += 1
        self.message_user(
            request,
            f"Regenerated embeddings for {profile_count} profile(s) "
            f"({total_enrolled} face vector(s) stored).",
        )


@admin.register(FaceEmbedding)
class FaceEmbeddingAdmin(admin.ModelAdmin):
    list_display = ["profile", "model_name", "updated_at"]
    search_fields = ["profile__name", "model_name"]


@admin.register(FaceEmbeddingVector)
class FaceEmbeddingVectorAdmin(admin.ModelAdmin):
    list_display = ["profile", "source_photo", "model_name", "vector_dim", "updated_at"]
    list_filter = ["model_name"]
    search_fields = ["profile__name"]
    readonly_fields = ["created_at", "updated_at"]

    @admin.display(description="dimensions")
    def vector_dim(self, obj: FaceEmbeddingVector) -> int:
        return len(obj.vector) if obj.vector else 0


@admin.register(ScanEvent)
class ScanEventAdmin(admin.ModelAdmin):
    list_display = ["created_at", "success", "matched_profile", "confidence"]
    list_filter = ["success", "created_at"]
    search_fields = ["matched_profile__name", "requester_identifier"]
    readonly_fields = ["created_at"]

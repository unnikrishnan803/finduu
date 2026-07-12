from django.db import models


class PersonProfile(models.Model):
    name = models.CharField(max_length=160)
    nickname = models.CharField(max_length=80, blank=True)
    bio = models.TextField(blank=True)
    organization = models.CharField("college / company", max_length=180, blank=True)
    role = models.CharField(max_length=120, blank=True)
    skills = models.JSONField(default=list, blank=True)
    social_links = models.JSONField(default=list, blank=True)
    profile_photo = models.ImageField(upload_to="profiles/", blank=True, null=True)
    is_active = models.BooleanField(default=True)
    is_searchable = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["name"]

    def __str__(self) -> str:
        return self.name


class FacePhoto(models.Model):
    profile = models.ForeignKey(
        PersonProfile,
        related_name="face_photos",
        on_delete=models.CASCADE,
    )
    image = models.ImageField(upload_to="face_photos/")
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["created_at"]

    def __str__(self) -> str:
        return f"{self.profile.name} face photo"


class FaceEmbedding(models.Model):
    """Legacy single-vector embedding (kept for backward-compatibility).

    The active matching engine uses :model:`FaceEmbeddingVector` which stores
    one row per enrolled face photo and supports multi-vector comparison.
    """

    profile = models.OneToOneField(
        PersonProfile,
        related_name="embedding",
        on_delete=models.CASCADE,
    )
    vector = models.JSONField(default=list, blank=True)
    model_name = models.CharField(max_length=80, default="insightface-placeholder")
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self) -> str:
        return f"{self.profile.name} embedding"


class FaceEmbeddingVector(models.Model):
    """Per-photo ArcFace embedding.

    One row is created for each enrolled :model:`FacePhoto`.  The matching
    engine compares the query embedding against every row and picks the
    highest-scoring person.
    """

    profile = models.ForeignKey(
        PersonProfile,
        related_name="embedding_vectors",
        on_delete=models.CASCADE,
    )
    source_photo = models.ForeignKey(
        FacePhoto,
        related_name="embedding_vectors",
        null=True,
        blank=True,
        on_delete=models.SET_NULL,
    )
    # 512-dimensional normalised ArcFace vector stored as a JSON list of floats.
    vector = models.JSONField(default=list)
    model_name = models.CharField(max_length=80, default="buffalo_l")
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["profile", "created_at"]

    def __str__(self) -> str:
        return f"{self.profile.name} embedding vector #{self.pk}"


class ScanEvent(models.Model):
    matched_profile = models.ForeignKey(
        PersonProfile,
        blank=True,
        null=True,
        on_delete=models.SET_NULL,
    )
    success = models.BooleanField(default=False)
    confidence = models.FloatField(default=0)
    requester_identifier = models.CharField(max_length=160, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-created_at"]

    def __str__(self) -> str:
        return self.matched_profile.name if self.matched_profile else "No match"


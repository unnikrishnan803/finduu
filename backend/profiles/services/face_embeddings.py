"""Face recognition service using InsightFace (ArcFace / RetinaFace).

Pipeline
--------
Enrollment
  1. For each FacePhoto belonging to a PersonProfile, decode the image.
  2. Detect + align the face using RetinaFace (part of buffalo_l model pack).
  3. Generate a 512-d ArcFace embedding and L2-normalise it.
  4. Persist one FaceEmbeddingVector row per photo.

Matching
  1. Decode the uploaded image.
  2. Check quality: exactly one face, face confidence ≥ MIN_FACE_CONFIDENCE,
     face area ≥ MIN_FACE_AREA_RATIO of the frame.
  3. Generate the query embedding.
  4. Compute cosine similarity against every stored FaceEmbeddingVector.
  5. Find the person with the highest per-photo score.
  6. Return that person if the score ≥ settings.FACE_MATCH_THRESHOLD, else None.
"""

from __future__ import annotations

import io
import logging
from typing import TYPE_CHECKING

import cv2
import numpy as np

from django.conf import settings

if TYPE_CHECKING:
    from profiles.models import FaceEmbeddingVector, PersonProfile

logger = logging.getLogger(__name__)

# ── Quality gate constants ─────────────────────────────────────────────────────
# Minimum RetinaFace detection confidence (0–1).
MIN_FACE_CONFIDENCE: float = 0.80
# Minimum fraction of the frame area the face bounding-box must cover.
MIN_FACE_AREA_RATIO: float = 0.02

# ── Lazy model loader ──────────────────────────────────────────────────────────
_face_app = None


def _get_face_app():
    """Return the InsightFace FaceAnalysis app, loading it on first call.

    The model pack (~300 MB) is downloaded automatically to ~/.insightface on
    first use.  Set the INSIGHTFACE_HOME env-var to redirect the cache.
    """
    global _face_app  # noqa: PLW0603
    if _face_app is None:
        try:
            import insightface  # noqa: PLC0415
            from insightface.app import FaceAnalysis  # noqa: PLC0415

            model_name = getattr(settings, "INSIGHTFACE_MODEL", "buffalo_l")
            app = FaceAnalysis(
                name=model_name,
                # Only load the recognition + detection sub-models.
                allowed_modules=["detection", "recognition"],
            )
            # ctx_id=-1 → CPU; 0 → first CUDA GPU.
            app.prepare(ctx_id=-1, det_size=(640, 640))
            _face_app = app
            logger.info("InsightFace model '%s' loaded successfully.", model_name)
        except Exception as exc:
            logger.exception("Failed to load InsightFace model: %s", exc)
            raise RuntimeError(
                f"InsightFace could not be initialised: {exc}"
            ) from exc
    return _face_app


# ── Internal helpers ───────────────────────────────────────────────────────────

def _decode_image(source) -> np.ndarray:
    """Decode *source* (bytes, file-like, or path string) to a BGR ndarray."""
    if isinstance(source, (bytes, bytearray, memoryview)):
        raw = np.frombuffer(bytes(source), dtype=np.uint8)
    else:
        # Django FieldFile / InMemoryUploadedFile
        source.seek(0)
        raw = np.frombuffer(source.read(), dtype=np.uint8)

    img = cv2.imdecode(raw, cv2.IMREAD_COLOR)
    if img is None:
        raise ValueError("Could not decode image — unsupported format or corrupt data.")
    return img


def _l2_normalize(vec: np.ndarray) -> np.ndarray:
    """Return the L2-normalised version of *vec* (safe against zero vector)."""
    norm = np.linalg.norm(vec)
    return vec / norm if norm > 1e-10 else vec


def _cosine_similarity(a: np.ndarray, b: np.ndarray) -> float:
    """Cosine similarity between two L2-normalised vectors (dot product)."""
    return float(np.dot(a, b))


# ── Public API ─────────────────────────────────────────────────────────────────

def check_image_quality(img: np.ndarray) -> list[dict]:
    """Detect faces and validate quality.

    Returns the list of detected Face objects from InsightFace on success.

    Raises
    ------
    ValueError
        With a human-readable message if quality checks fail.
    """
    app = _get_face_app()
    faces = app.get(img)

    if not faces:
        raise ValueError(
            "No face detected. Make sure your face is clearly visible and well-lit."
        )
    if len(faces) > 1:
        raise ValueError(
            "Multiple faces detected in the frame. Only one person should be in the frame."
        )

    face = faces[0]

    # Detection confidence check
    det_score = float(face.det_score) if hasattr(face, "det_score") else 1.0
    if det_score < MIN_FACE_CONFIDENCE:
        raise ValueError(
            f"Face detection confidence too low ({det_score:.0%}). "
            "Try better lighting or move closer to the camera."
        )

    # Face area check (bounding box relative to frame)
    h, w = img.shape[:2]
    frame_area = h * w
    if frame_area > 0:
        bbox = face.bbox  # [x1, y1, x2, y2]
        face_area = max(0.0, (bbox[2] - bbox[0])) * max(0.0, (bbox[3] - bbox[1]))
        if face_area / frame_area < MIN_FACE_AREA_RATIO:
            raise ValueError(
                "Face is too small in the frame. Move closer to the camera."
            )

    return faces


def generate_embedding_from_image(img: np.ndarray) -> np.ndarray:
    """Generate a quality-checked, L2-normalised 512-d ArcFace embedding.

    Parameters
    ----------
    img:
        BGR ndarray (as returned by OpenCV).

    Returns
    -------
    np.ndarray
        512-dimensional float32 vector, L2-normalised.

    Raises
    ------
    ValueError
        If quality checks fail (see :func:`check_image_quality`).
    RuntimeError
        If the ArcFace model returns no embedding.
    """
    faces = check_image_quality(img)
    embedding = faces[0].embedding
    if embedding is None:
        raise RuntimeError(
            "ArcFace model returned no embedding.  "
            "Ensure the 'recognition' module is loaded."
        )
    return _l2_normalize(np.array(embedding, dtype=np.float32))


def enroll_profile_embeddings(profile: "PersonProfile") -> int:
    """Generate and store one :model:`FaceEmbeddingVector` per face photo.

    Skips photos where no face is detected (logs a warning instead of raising).
    Deletes any existing vectors for the profile before re-enrolling so that
    stale data from old photos is removed.

    Parameters
    ----------
    profile:
        The :model:`PersonProfile` whose ``face_photos`` will be enrolled.

    Returns
    -------
    int
        Number of successfully enrolled photos.
    """
    from profiles.models import FaceEmbeddingVector  # noqa: PLC0415

    # Remove stale embeddings first.
    FaceEmbeddingVector.objects.filter(profile=profile).delete()

    model_name = getattr(settings, "INSIGHTFACE_MODEL", "buffalo_l")
    enrolled = 0

    for photo in profile.face_photos.all():
        try:
            img = _decode_image(photo.image)
            embedding = generate_embedding_from_image(img)
            FaceEmbeddingVector.objects.create(
                profile=profile,
                source_photo=photo,
                vector=embedding.tolist(),
                model_name=model_name,
            )
            enrolled += 1
        except (ValueError, RuntimeError) as exc:
            logger.warning(
                "Skipped photo %s for profile '%s': %s",
                photo.pk,
                profile.name,
                exc,
            )

    logger.info(
        "Enrolled %d/%d photos for profile '%s'.",
        enrolled,
        profile.face_photos.count(),
        profile.name,
    )
    return enrolled


def match_face_against_profiles(uploaded_image) -> tuple["PersonProfile | None", float]:
    """Find the best-matching profile for an uploaded face image.

    Algorithm
    ---------
    1. Decode the image.
    2. Run quality checks (single clear face).
    3. Generate a query embedding.
    4. Compute cosine similarity against every :model:`FaceEmbeddingVector`.
    5. Track the best (highest) score per person.
    6. Return the winner if their score ≥ ``settings.FACE_MATCH_THRESHOLD``.

    Parameters
    ----------
    uploaded_image:
        A Django ``UploadedFile`` (or any file-like with ``.read()``).

    Returns
    -------
    tuple[PersonProfile | None, float]
        Matched profile and similarity score (0–1), or ``(None, 0)`` for no
        match.

    Raises
    ------
    ValueError
        Propagated from :func:`generate_embedding_from_image` for quality
        failures so the view can return HTTP 422 with the message.
    """
    from profiles.models import FaceEmbeddingVector  # noqa: PLC0415

    threshold = getattr(settings, "FACE_MATCH_THRESHOLD", 0.45)

    # Decode + quality-check + embed the query image.
    # ValueError is intentionally NOT caught here — let the view handle it.
    img = _decode_image(uploaded_image)
    query_embedding = generate_embedding_from_image(img)

    # Fetch all vectors for active, searchable profiles.
    vectors: list[FaceEmbeddingVector] = list(
        FaceEmbeddingVector.objects.filter(
            profile__is_active=True,
            profile__is_searchable=True,
        ).select_related("profile")
    )

    if not vectors:
        logger.info("No enrolled embeddings found in the database.")
        return None, 0.0

    # ── Cosine similarity search ──────────────────────────────────────────────
    best_score: float = -1.0
    best_profile: "PersonProfile | None" = None

    # Group by profile to find per-person maximum score.
    person_scores: dict[int, tuple["PersonProfile", float]] = {}

    for vec_obj in vectors:
        stored = np.array(vec_obj.vector, dtype=np.float32)
        if stored.shape[0] == 0:
            continue
        stored = _l2_normalize(stored)
        score = _cosine_similarity(query_embedding, stored)

        profile_id = vec_obj.profile_id
        if profile_id not in person_scores or score > person_scores[profile_id][1]:
            person_scores[profile_id] = (vec_obj.profile, score)

    # Find the global winner.
    for profile, score in person_scores.values():
        if score > best_score:
            best_score = score
            best_profile = profile

    logger.info(
        "Best match: '%s' with score %.4f (threshold %.2f).",
        best_profile.name if best_profile else "none",
        best_score,
        threshold,
    )

    if best_score >= threshold:
        return best_profile, round(best_score, 4)

    return None, 0.0


# ── Legacy shim ────────────────────────────────────────────────────────────────

def generate_profile_embedding(profile: "PersonProfile"):
    """Legacy shim — delegates to :func:`enroll_profile_embeddings`.

    Kept so that any direct callers using the old name continue to work.
    """
    enroll_profile_embeddings(profile)

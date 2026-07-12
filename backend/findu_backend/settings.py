import os
from pathlib import Path

import dj_database_url  # pip install dj-database-url

BASE_DIR = Path(__file__).resolve().parent.parent

SECRET_KEY = os.getenv("DJANGO_SECRET_KEY", "findu-dev-secret-key")
DEBUG = os.getenv("DJANGO_DEBUG", "1") == "1"
# Build allowed hosts list from env var.
# Render sets RENDER_EXTERNAL_HOSTNAME automatically; add it as well.
_raw_hosts = os.getenv("DJANGO_ALLOWED_HOSTS", "localhost,127.0.0.1")
ALLOWED_HOSTS: list[str] = [
    host.strip() for host in _raw_hosts.split(",") if host.strip()
]
# Always allow the Render-assigned hostname.
if _render_host := os.getenv("RENDER_EXTERNAL_HOSTNAME"):
    ALLOWED_HOSTS.append(_render_host)

INSTALLED_APPS = [
    "django.contrib.admin",
    "django.contrib.auth",
    "django.contrib.contenttypes",
    "django.contrib.sessions",
    "django.contrib.messages",
    "django.contrib.staticfiles",
    "corsheaders",
    "rest_framework",
    "rest_framework.authtoken",
    "profiles",
]

MIDDLEWARE = [
    "django.middleware.security.SecurityMiddleware",
    # WhiteNoise must come directly after SecurityMiddleware
    "whitenoise.middleware.WhiteNoiseMiddleware",
    "corsheaders.middleware.CorsMiddleware",
    "django.contrib.sessions.middleware.SessionMiddleware",
    "django.middleware.common.CommonMiddleware",
    "django.middleware.csrf.CsrfViewMiddleware",
    "django.contrib.auth.middleware.AuthenticationMiddleware",
    "django.contrib.messages.middleware.MessageMiddleware",
    "django.middleware.clickjacking.XFrameOptionsMiddleware",
]

ROOT_URLCONF = "findu_backend.urls"

TEMPLATES = [
    {
        "BACKEND": "django.template.backends.django.DjangoTemplates",
        "DIRS": [],
        "APP_DIRS": True,
        "OPTIONS": {
            "context_processors": [
                "django.template.context_processors.request",
                "django.contrib.auth.context_processors.auth",
                "django.contrib.messages.context_processors.messages",
            ],
        },
    },
]

WSGI_APPLICATION = "findu_backend.wsgi.application"

# ── Database ──────────────────────────────────────────────────────────────────
# Priority order:
#  1. DATABASE_URL  — set by Render when a PostgreSQL database is attached.
#  2. POSTGRES_DB   — legacy individual env vars (PythonAnywhere / manual).
#  3. SQLite        — local development fallback.
if _db_url := os.getenv("DATABASE_URL"):
    # dj-database-url parses postgres://... or postgresql://... strings.
    DATABASES = {
        "default": dj_database_url.config(
            default=_db_url,
            conn_max_age=600,
            conn_health_checks=True,
        )
    }
elif os.getenv("POSTGRES_DB"):
    DATABASES = {
        "default": {
            "ENGINE": "django.db.backends.postgresql",
            "NAME": os.getenv("POSTGRES_DB"),
            "USER": os.getenv("POSTGRES_USER", "postgres"),
            "PASSWORD": os.getenv("POSTGRES_PASSWORD", ""),
            "HOST": os.getenv("POSTGRES_HOST", "localhost"),
            "PORT": os.getenv("POSTGRES_PORT", "5432"),
        }
    }
else:
    DATABASES = {
        "default": {
            "ENGINE": "django.db.backends.sqlite3",
            "NAME": BASE_DIR / "db.sqlite3",
        }
    }

AUTH_PASSWORD_VALIDATORS = [
    {
        "NAME": "django.contrib.auth.password_validation.UserAttributeSimilarityValidator",
    },
    {
        "NAME": "django.contrib.auth.password_validation.MinimumLengthValidator",
    },
    {
        "NAME": "django.contrib.auth.password_validation.CommonPasswordValidator",
    },
    {
        "NAME": "django.contrib.auth.password_validation.NumericPasswordValidator",
    },
]

LANGUAGE_CODE = "en-us"
TIME_ZONE = "Asia/Kolkata"
USE_I18N = True
USE_TZ = True

# ── Static & media files ──────────────────────────────────────────────────────
STATIC_URL = "static/"
STATIC_ROOT = BASE_DIR / "staticfiles"

# Django 4.2+ uses STORAGES dict; WhiteNoise backend for static files.
STORAGES = {
    "default": {
        "BACKEND": "django.core.files.storage.FileSystemStorage",
    },
    "staticfiles": {
        "BACKEND": "whitenoise.storage.CompressedManifestStaticFilesStorage",
    },
}

MEDIA_URL = "media/"
# Allow overriding MEDIA_ROOT via env var so PythonAnywhere can point to a
# persistent directory outside the project tree if needed.
MEDIA_ROOT = Path(os.getenv("MEDIA_ROOT", str(BASE_DIR / "media")))

DEFAULT_AUTO_FIELD = "django.db.models.BigAutoField"

# ── CORS ──────────────────────────────────────────────────────────────────────
# In production set CORS_ALLOWED_ORIGINS to your real domains via env-var.
# During development allow all origins.
_cors_origins = os.getenv("CORS_ALLOWED_ORIGINS", "")
if _cors_origins:
    CORS_ALLOWED_ORIGINS = [o.strip() for o in _cors_origins.split(",") if o.strip()]
else:
    CORS_ALLOW_ALL_ORIGINS = True  # dev only — tighten in prod

# ── Face recognition ──────────────────────────────────────────────────────────
# Cosine-similarity threshold (0–1). Increase to be stricter; decrease to be
# more lenient. 0.45 is a safe starting point for normalised ArcFace vectors.
FACE_MATCH_THRESHOLD = float(os.getenv("FACE_MATCH_THRESHOLD", "0.45"))

# InsightFace model pack name.
# buffalo_sc (~50 MB)  — compact/fast, fits in 400 MB disk quota. Default.
# buffalo_l  (~300 MB) — larger ResNet50 model, higher accuracy on hard images.
#                        Switch to this only if you have spare disk quota.
INSIGHTFACE_MODEL = os.getenv("INSIGHTFACE_MODEL", "buffalo_sc")

# Directory where InsightFace stores downloaded model weights.
# On PythonAnywhere point this to a persistent path, e.g.:
#   INSIGHTFACE_HOME=/home/findu803/.insightface
if _insightface_home := os.getenv("INSIGHTFACE_HOME"):
    os.environ["INSIGHTFACE_HOME"] = _insightface_home

# ── REST Framework ────────────────────────────────────────────────────────────
REST_FRAMEWORK = {
    "DEFAULT_PERMISSION_CLASSES": [
        "rest_framework.permissions.IsAuthenticated",
    ],
    "DEFAULT_AUTHENTICATION_CLASSES": [
        # Token auth — used by the Flutter mobile and web apps.
        "rest_framework.authentication.TokenAuthentication",
        # Session auth — used by the Django Admin and browser-based tools.
        "rest_framework.authentication.SessionAuthentication",
    ],
}

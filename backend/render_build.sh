#!/usr/bin/env bash
# =============================================================================
# FindU — Render Build Script
# =============================================================================
# Render runs this script during every deploy (inside the backend/ directory).
# It installs dependencies, downloads the InsightFace model, runs migrations,
# and collects static files.
#
# Render sets these env vars automatically:
#   PYTHON_VERSION, PORT, RENDER_EXTERNAL_URL, DATABASE_URL (if DB attached)
# =============================================================================

set -o errexit   # Exit immediately on error
set -o nounset   # Error on unset variables

echo ""
echo "============================================="
echo "  FindU — Render Build"
echo "============================================="
echo ""

# ── 1. Upgrade pip ────────────────────────────────────────────────────────────
echo "[1/5] Upgrading pip..."
pip install --upgrade pip --quiet
echo "      Done."

# ── 2. Install Python packages ────────────────────────────────────────────────
echo ""
echo "[2/5] Installing Python packages..."
pip install --no-cache-dir -r requirements.txt
echo "      Done."

# ── 3. Download InsightFace model ─────────────────────────────────────────────
echo ""
echo "[3/5] Checking / downloading InsightFace model..."

MODEL_NAME="${INSIGHTFACE_MODEL:-buffalo_sc}"
INSIGHTFACE_HOME="${INSIGHTFACE_HOME:-/opt/render/project/src/backend/.insightface}"
MODEL_DIR="$INSIGHTFACE_HOME/models/$MODEL_NAME"

mkdir -p "$INSIGHTFACE_HOME/models"

if [ -d "$MODEL_DIR" ] && [ "$(ls -A "$MODEL_DIR"/*.onnx 2>/dev/null | wc -l)" -gt 0 ]; then
    echo "      Model '$MODEL_NAME' already present at $MODEL_DIR — skipping download."
else
    echo "      Downloading '$MODEL_NAME' model (this may take a few minutes)..."
    python - <<PYEOF
import os
os.environ.setdefault("INSIGHTFACE_HOME", "$INSIGHTFACE_HOME")
# Import insightface which will auto-download the model pack on prepare().
from insightface.app import FaceAnalysis
app = FaceAnalysis(name="$MODEL_NAME", allowed_modules=["detection", "recognition"])
app.prepare(ctx_id=-1, det_size=(640, 640))
print("      Model downloaded and prepared successfully.")
PYEOF
fi
echo "      InsightFace model ready."

# ── 4. Run database migrations ────────────────────────────────────────────────
echo ""
echo "[4/5] Running database migrations..."
python manage.py migrate --noinput
echo "      Migrations done."

# ── 5. Collect static files ───────────────────────────────────────────────────
echo ""
echo "[5/5] Collecting static files..."
python manage.py collectstatic --noinput
echo "      Static files collected."

echo ""
echo "============================================="
echo "  Build complete! Render will now start"
echo "  gunicorn to serve the app."
echo "============================================="
echo ""
echo "  IMPORTANT — after first deploy:"
echo "  1. Open the Render Shell tab and run:"
echo "       python manage.py createsuperuser"
echo "  2. Copy your service URL from the Render dashboard"
echo "     and update baseUrl in:"
echo "       lib/src/services/recognition_service.dart"
echo ""

#!/usr/bin/env bash
# =============================================================================
# FindU — PythonAnywhere FREE Plan Auto-Setup Script
# =============================================================================
# HOW TO USE:
#   BEFORE running this script, do step 0 on your LOCAL machine:
#
#   0. Download the InsightFace model locally:
#        pip install insightface onnxruntime
#        python download_model.py
#      Then upload the output folder to PythonAnywhere (see instructions below).
#      WHY: Free plan has no outbound internet — models cannot be auto-downloaded.
#
#   1. Upload your backend/ folder to PythonAnywhere
#   2. Open a Bash console on PythonAnywhere
#   3. Run: bash setup.sh YOUR_USERNAME
#
# Disk budget (fits in 512 MB free quota):
#   buffalo_sc model : ~50 MB  (uploaded manually)
#   pip packages     : ~200 MB (cache cleared after install)
#   project + static : ~10 MB
#   Total            : ~260 MB ✓
# =============================================================================

set -e

PA_USER="${1:-findu803}"
if [ -z "$PA_USER" ]; then
  echo "Usage: bash setup.sh YOUR_PYTHONANYWHERE_USERNAME"
  exit 1
fi

PROJECT_DIR="/home/$PA_USER/findu/backend"
VENV_NAME="findu-env"
PYTHON_VERSION="python3.11"
INSIGHTFACE_HOME="/home/$PA_USER/.insightface"

echo ""
echo "============================================="
echo "  FindU Auto-Setup for PythonAnywhere"
echo "  User : $PA_USER"
echo "  Dir  : $PROJECT_DIR"
echo "============================================="
echo ""

# ── 1. Verify project directory exists ────────────────────────────────────────
if [ ! -d "$PROJECT_DIR" ]; then
  echo "ERROR: $PROJECT_DIR not found."
  echo "Please upload your backend/ folder to /home/$PA_USER/findu/backend/ first."
  exit 1
fi

# ── 2. Create virtualenv ───────────────────────────────────────────────────────
echo "[1/9] Creating virtualenv '$VENV_NAME' with $PYTHON_VERSION ..."
if [ -d "/home/$PA_USER/.virtualenvs/$VENV_NAME" ]; then
  echo "      Virtualenv already exists — skipping creation."
else
  mkvirtualenv "$VENV_NAME" --python="$PYTHON_VERSION"
fi

# Activate the virtualenv
source "/home/$PA_USER/.virtualenvs/$VENV_NAME/bin/activate"
echo "      Virtualenv activated."

# ── 3. Install Python dependencies ────────────────────────────────────────────
echo ""
echo "[2/9] Installing Python packages (this may take several minutes) ..."
pip install --upgrade pip -q
# --no-cache-dir keeps the pip cache from eating disk space during install.
pip install --no-cache-dir -r "$PROJECT_DIR/requirements.txt"
echo "      Packages installed."

# Clear any pip cache that may have accumulated (saves 100-150 MB).
echo "      Clearing pip cache to free disk space ..."
pip cache purge 2>/dev/null || true
echo "      Pip cache cleared."

# ── 4. Generate a secret key ──────────────────────────────────────────────────
echo ""
echo "[3/9] Generating Django secret key ..."
SECRET_KEY=$(python -c "import secrets; print(secrets.token_urlsafe(50))")
echo "      Secret key generated."

# ── 5. Write .env file ────────────────────────────────────────────────────────
echo ""
echo "[4/9] Writing environment file to $PROJECT_DIR/.env ..."
mkdir -p "$INSIGHTFACE_HOME"
cat > "$PROJECT_DIR/.env" <<EOF
DJANGO_SECRET_KEY=$SECRET_KEY
DJANGO_DEBUG=0
DJANGO_ALLOWED_HOSTS=$PA_USER.pythonanywhere.com
FACE_MATCH_THRESHOLD=0.45
# buffalo_sc (~50 MB) keeps total disk usage under 400 MB.
# Switch to buffalo_l (~300 MB) only if you have extra quota and need
# higher accuracy on difficult/low-quality images.
INSIGHTFACE_MODEL=buffalo_sc
INSIGHTFACE_HOME=$INSIGHTFACE_HOME
EOF
echo "      .env file created."

# ── 6. Update WSGI config ─────────────────────────────────────────────────────
echo ""
echo "[5/9] Writing PythonAnywhere WSGI file ..."
WSGI_OUT="/var/www/${PA_USER}_pythonanywhere_com_wsgi.py"

cat > "$WSGI_OUT" <<WSGI
import os, sys
from pathlib import Path

# ── Project path ──────────────────────────────────────────────────────────────
path = '$PROJECT_DIR'
if path not in sys.path:
    sys.path.insert(0, path)

# ── Load .env ─────────────────────────────────────────────────────────────────
env_file = Path(path) / '.env'
if env_file.exists():
    for line in env_file.read_text().splitlines():
        line = line.strip()
        if line and not line.startswith('#') and '=' in line:
            key, _, val = line.partition('=')
            os.environ.setdefault(key.strip(), val.strip())

os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'findu_backend.settings')

from django.core.wsgi import get_wsgi_application
application = get_wsgi_application()
WSGI

echo "      WSGI file written to $WSGI_OUT"

# ── 7. Run Django management commands ────────────────────────────────────────
echo ""
echo "[6/9] Running database migrations ..."
cd "$PROJECT_DIR"

# Export env vars for this session
export DJANGO_SECRET_KEY="$SECRET_KEY"
export DJANGO_DEBUG="0"
export DJANGO_ALLOWED_HOSTS="$PA_USER.pythonanywhere.com"
export INSIGHTFACE_HOME="$INSIGHTFACE_HOME"

python manage.py migrate --noinput
echo "      Migrations done (includes authtoken tables)."

# ── 8. Collect static files ───────────────────────────────────────────────────
echo ""
echo "[7/9] Collecting static files ..."
python manage.py collectstatic --noinput
echo "      Static files collected."

# ── 9. Verify model files ─────────────────────────────────────────────────────
echo ""
echo "[8/9] Checking InsightFace model files ..."
MODEL_DIR="$INSIGHTFACE_HOME/models/buffalo_sc"
if [ -d "$MODEL_DIR" ] && [ "$(ls -A "$MODEL_DIR"/*.onnx 2>/dev/null | wc -l)" -gt 0 ]; then
  echo "      Model files found at: $MODEL_DIR"
  ls -lh "$MODEL_DIR"/*.onnx 2>/dev/null | awk '{print "       " $5 "  " $9}'
else
  echo ""
  echo "  !! MODEL FILES NOT FOUND at $MODEL_DIR"
  echo ""
  echo "  The free plan cannot download models from the internet."
  echo "  You must upload them manually. Steps:"
  echo ""
  echo "  1. On your LOCAL machine run:"
  echo "       pip install insightface onnxruntime"
  echo "       python download_model.py"
  echo ""
  echo "  2. Zip the output:"
  echo "       cd insightface_models && zip -r buffalo_sc.zip models/"
  echo ""
  echo "  3. Upload buffalo_sc.zip via the PythonAnywhere Files tab."
  echo ""
  echo "  4. In this Bash console, unzip it:"
  echo "       mkdir -p ~/.insightface"
  echo "       unzip ~/buffalo_sc.zip -d ~/.insightface/"
  echo ""
  echo "  5. Re-run this script OR just reload the web app."
  echo ""
fi

# ── Done ──────────────────────────────────────────────────────────────────────
echo ""
echo "[9/9] Done!"
echo ""
echo "============================================="
echo "  Setup complete!"
echo "============================================="
echo ""
echo "NEXT STEPS — do these in the PythonAnywhere Web tab:"
echo ""
echo "  1. Go to: https://www.pythonanywhere.com/user/$PA_USER/webapps/"
echo "     If you have no web app yet:"
echo "       Add new web app → Manual configuration → Python 3.11"
echo ""
echo "  2. Virtualenv path:"
echo "     /home/$PA_USER/.virtualenvs/$VENV_NAME"
echo ""
echo "  3. WSGI file is already written at:"
echo "     $WSGI_OUT"
echo "     (No manual edit needed — the script set it up)"
echo ""
echo "  4. Add these Static Files mappings in the Web tab:"
echo "     URL: /static/   →  Directory: $PROJECT_DIR/staticfiles"
echo "     URL: /media/    →  Directory: $PROJECT_DIR/media"
echo ""
echo "  5. Create your admin superuser (do this ONCE):"
echo "     workon $VENV_NAME"
echo "     cd $PROJECT_DIR"
echo "     python manage.py createsuperuser"
echo ""
echo "  6. Click RELOAD in the Web tab."
echo ""
echo "  Your API will be live at:"
echo "  https://$PA_USER.pythonanywhere.com/api/"
echo ""
echo "  Endpoints:"
echo "  POST /api/auth/login/   ← Flutter login (returns token)"
echo "  POST /api/scan/         ← Face scan (Authorization: Token <key>)"
echo "  GET  /api/dashboard/    ← Admin dashboard stats"
echo "  GET  /api/analytics/    ← Admin analytics"
echo "  Django Admin: https://$PA_USER.pythonanywhere.com/admin/"
echo ""

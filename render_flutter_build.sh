#!/usr/bin/env bash
# =============================================================================
# FindU — Flutter Web Build Script for Render
# =============================================================================
# Render runs this from the repo root to build the Flutter web app.
# Output is placed in build/web/ which Render then serves as a static site.
#
# This script:
#   1. Downloads Flutter SDK (Render has internet access)
#   2. Adds flutter to PATH
#   3. Runs flutter pub get
#   4. Runs flutter build web --release
# =============================================================================

set -o errexit
set -o nounset

echo ""
echo "============================================="
echo "  FindU — Flutter Web Build for Render"
echo "============================================="
echo ""

FLUTTER_VERSION="3.32.0"     # Pin to a stable version
FLUTTER_DIR=".flutter-sdk"

# ── 1. Install Flutter SDK ────────────────────────────────────────────────────
echo "[1/4] Setting up Flutter SDK..."

if [ -d "$FLUTTER_DIR" ] && [ -f "$FLUTTER_DIR/bin/flutter" ]; then
    echo "      Flutter already installed — skipping download."
else
    echo "      Downloading Flutter $FLUTTER_VERSION..."
    mkdir -p "$FLUTTER_DIR"
    curl -fsSL \
        "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
        -o /tmp/flutter.tar.xz
    tar xf /tmp/flutter.tar.xz -C .
    mv flutter "$FLUTTER_DIR"
    rm /tmp/flutter.tar.xz
    echo "      Flutter downloaded and extracted."
fi

export PATH="$FLUTTER_DIR/bin:$PATH"
flutter --version
echo "      Flutter ready."

# ── 2. Disable analytics & accept licenses ────────────────────────────────────
echo ""
echo "[2/4] Configuring Flutter..."
flutter config --no-analytics 2>/dev/null || true
flutter doctor 2>/dev/null || true
echo "      Done."

# ── 3. Install Dart packages ──────────────────────────────────────────────────
echo ""
echo "[3/4] Running flutter pub get..."
flutter pub get
echo "      Packages installed."

# ── 4. Build Flutter web ──────────────────────────────────────────────────────
echo ""
echo "[4/4] Building Flutter web app..."
flutter build web \
    --release \
    --web-renderer canvaskit \
    --no-sound-null-safety 2>/dev/null || \
flutter build web \
    --release \
    --web-renderer canvaskit

echo "      Flutter web build complete."
echo ""
echo "  Output: build/web/"
echo "  Render will serve this directory."
echo ""
echo "============================================="
echo "  Build complete!"
echo "============================================="

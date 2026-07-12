#!/usr/bin/env python3
"""
FindU — InsightFace Model Downloader
=====================================
Run this script on your LOCAL machine (Windows/Mac/Linux) to download the
InsightFace model weights, then upload them to PythonAnywhere.

WHY: PythonAnywhere free plan blocks outbound internet at runtime, so the
     model cannot be auto-downloaded on the server. You download it here
     and upload the folder manually.

USAGE:
    pip install insightface onnxruntime
    python download_model.py

OUTPUT: Creates a folder called  insightface_models/buffalo_sc/
        Upload that folder to PythonAnywhere as shown below.
"""

import os
import sys
from pathlib import Path

MODEL_NAME = "buffalo_sc"
OUTPUT_DIR = Path(__file__).parent / "insightface_models"

print(f"\nFindU — Downloading InsightFace '{MODEL_NAME}' model")
print("=" * 52)

# Point InsightFace cache to our output directory.
os.environ["INSIGHTFACE_HOME"] = str(OUTPUT_DIR)

try:
    from insightface.app import FaceAnalysis
except ImportError:
    print("\nERROR: insightface is not installed.")
    print("Run:  pip install insightface onnxruntime")
    sys.exit(1)

print(f"\nDownloading to: {OUTPUT_DIR / 'models' / MODEL_NAME}/")
print("This downloads ~50 MB — please wait ...\n")

app = FaceAnalysis(
    name=MODEL_NAME,
    root=str(OUTPUT_DIR),
    allowed_modules=["detection", "recognition"],
)
app.prepare(ctx_id=-1, det_size=(640, 640))

model_dir = OUTPUT_DIR / "models" / MODEL_NAME
files = list(model_dir.glob("*.onnx"))
total_mb = sum(f.stat().st_size for f in files) / 1024 / 1024

print("\n" + "=" * 52)
print(f"  Model downloaded successfully!")
print(f"  Files : {len(files)} .onnx files")
print(f"  Size  : {total_mb:.1f} MB")
print(f"  Folder: {model_dir}")
print("=" * 52)
print("""
NEXT STEP — Upload to PythonAnywhere:

  Option A: Drag & drop via Files tab
    1. Go to https://www.pythonanywhere.com → Files tab
    2. Navigate to /home/YOUR_USERNAME/
    3. Create folder: .insightface/models/
    4. Upload the contents of:
         insightface_models/models/buffalo_sc/
       into:
         /home/YOUR_USERNAME/.insightface/models/buffalo_sc/

  Option B: zip and upload
    Run on your local machine:
      cd insightface_models
      zip -r buffalo_sc.zip models/buffalo_sc/

    Then in a PythonAnywhere Bash console:
      cd ~
      mkdir -p .insightface/models
      # Upload buffalo_sc.zip via Files tab, then:
      unzip ~/buffalo_sc.zip -d ~/.insightface/

  After uploading, your .env on PythonAnywhere should have:
    INSIGHTFACE_HOME=/home/YOUR_USERNAME/.insightface
    INSIGHTFACE_MODEL=buffalo_sc
""")

import base64
from binascii import Error as Base64Error
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from io import BytesIO
import json
from pathlib import Path
from urllib.parse import urlparse
from uuid import uuid4
from datetime import datetime, timezone

import cv2
import numpy as np
from PIL import Image, ImageOps


ROOT = Path(__file__).resolve().parent
DATA_DIR = ROOT / "data"
DATA_FILE = DATA_DIR / "profiles.json"
MATCH_THRESHOLD = 0.62
MIN_MATCH_MARGIN = 0.035
FACE_CASCADE = cv2.CascadeClassifier(
    str(Path(cv2.data.haarcascades) / "haarcascade_frontalface_default.xml")
)
HOG = cv2.HOGDescriptor(
    _winSize=(96, 96),
    _blockSize=(16, 16),
    _blockStride=(8, 8),
    _cellSize=(8, 8),
    _nbins=9,
)


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def default_state() -> dict:
    return {"profiles": [], "scans": []}


def load_state() -> dict:
    if not DATA_FILE.exists():
        return default_state()
    try:
        data = json.loads(DATA_FILE.read_text(encoding="utf-8"))
    except json.JSONDecodeError:
        return default_state()
    return {
        "profiles": data.get("profiles", []),
        "scans": data.get("scans", []),
    }


def save_state(state: dict) -> None:
    DATA_DIR.mkdir(exist_ok=True)
    DATA_FILE.write_text(json.dumps(state, indent=2), encoding="utf-8")


def normalize_profile(profile: dict) -> dict:
    profile = dict(profile)
    profile.setdefault("id", str(uuid4()))
    profile.setdefault("name", "")
    profile.setdefault("nickname", "")
    profile.setdefault("organization", "")
    profile.setdefault("role", "")
    profile.setdefault("bio", "")
    profile.setdefault("skills", [])
    profile.setdefault("socialLinks", [])
    profile.setdefault("profileImage", "")
    profile.setdefault("faceImages", [])
    profile.setdefault("isSearchable", True)
    profile.setdefault("createdAt", now_iso())
    profile["updatedAt"] = now_iso()
    return profile


def decode_image_data(value: str | None):
    if not value:
        return None
    if "," in value and value.startswith("data:"):
        value = value.split(",", 1)[1]
    try:
        raw = base64.b64decode(value, validate=False)
        image = Image.open(BytesIO(raw))
        image = ImageOps.exif_transpose(image).convert("RGB")
    except (Base64Error, OSError, ValueError):
        return None
    return cv2.cvtColor(np.array(image), cv2.COLOR_RGB2BGR)


def largest_face_crop(image):
    height, width = image.shape[:2]
    scale = 1.0
    working = image
    longest_side = max(width, height)
    if longest_side > 900:
        scale = 900 / longest_side
        working = cv2.resize(image, (int(width * scale), int(height * scale)))

    gray = cv2.cvtColor(working, cv2.COLOR_BGR2GRAY)
    gray = cv2.equalizeHist(gray)
    faces = FACE_CASCADE.detectMultiScale(
        gray,
        scaleFactor=1.08,
        minNeighbors=5,
        minSize=(64, 64),
    )

    if len(faces):
        x, y, w, h = max(faces, key=lambda rect: rect[2] * rect[3])
        x = int(x / scale)
        y = int(y / scale)
        w = int(w / scale)
        h = int(h / scale)
        padding = int(max(w, h) * 0.35)
        left = max(0, x - padding)
        top = max(0, y - padding)
        right = min(width, x + w + padding)
        bottom = min(height, y + h + padding)
        return image[top:bottom, left:right], True

    side = int(min(width, height) * 0.72)
    left = max(0, (width - side) // 2)
    top = max(0, int(height * 0.38 - side / 2))
    return image[top : top + side, left : left + side], False


def l2_normalize(vector):
    vector = vector.astype(np.float32).reshape(-1)
    norm = np.linalg.norm(vector)
    if norm == 0:
        return vector
    return vector / norm


def sum_normalize(vector):
    vector = vector.astype(np.float32).reshape(-1)
    total = float(vector.sum())
    if total == 0:
        return vector
    return vector / total


def lbp_histogram(gray):
    small = cv2.resize(gray, (64, 64), interpolation=cv2.INTER_AREA)
    center = small[1:-1, 1:-1]
    codes = np.zeros(center.shape, dtype=np.uint8)
    offsets = [
        (-1, -1),
        (-1, 0),
        (-1, 1),
        (0, 1),
        (1, 1),
        (1, 0),
        (1, -1),
        (0, -1),
    ]
    for bit, (dy, dx) in enumerate(offsets):
        neighbor = small[1 + dy : 63 + dy, 1 + dx : 63 + dx]
        codes |= ((neighbor >= center) << bit).astype(np.uint8)
    return sum_normalize(np.bincount(codes.reshape(-1), minlength=256))


def image_descriptor(image):
    crop, face_detected = largest_face_crop(image)
    if crop.size == 0:
        return None

    resized = cv2.resize(crop, (96, 96), interpolation=cv2.INTER_AREA)
    gray = cv2.cvtColor(resized, cv2.COLOR_BGR2GRAY)
    gray = cv2.createCLAHE(clipLimit=2.0, tileGridSize=(8, 8)).apply(gray)

    hog = l2_normalize(HOG.compute(gray))
    lbp = lbp_histogram(gray)
    pixels = cv2.resize(gray, (24, 24), interpolation=cv2.INTER_AREA).astype(np.float32)
    pixels = (pixels - pixels.mean()) / (pixels.std() + 1e-6)
    pixels = l2_normalize(pixels)

    hsv = cv2.cvtColor(resized, cv2.COLOR_BGR2HSV)
    color = cv2.calcHist([hsv], [0, 1, 2], None, [12, 6, 4], [0, 180, 0, 256, 0, 256])

    return {
        "face_detected": face_detected,
        "hog": hog,
        "lbp": lbp,
        "pixels": pixels,
        "color": sum_normalize(color),
    }


def cosine_similarity(left, right):
    if left.size == 0 or right.size == 0:
        return 0.0
    score = float(np.dot(left, right) / ((np.linalg.norm(left) * np.linalg.norm(right)) + 1e-6))
    return max(0.0, min(1.0, score))


def histogram_intersection(left, right):
    return float(np.minimum(left, right).sum())


def descriptor_similarity(left, right):
    score = (
        0.42 * cosine_similarity(left["hog"], right["hog"])
        + 0.28 * histogram_intersection(left["lbp"], right["lbp"])
        + 0.20 * cosine_similarity(left["pixels"], right["pixels"])
        + 0.10 * histogram_intersection(left["color"], right["color"])
    )
    if not left["face_detected"] or not right["face_detected"]:
        score *= 0.92
    return max(0.0, min(1.0, score))


def profile_image_sources(profile: dict) -> list[str]:
    face_images = [item for item in profile.get("faceImages", []) if item]
    if face_images:
        return face_images
    profile_image = profile.get("profileImage")
    return [profile_image] if profile_image else []


def find_best_match(state: dict, scan_image_data: str | None) -> dict:
    scan_image = decode_image_data(scan_image_data)
    if scan_image is None:
        return {"profile": None, "score": 0.0, "reason": "no_valid_scan_image", "candidates": []}

    scan_descriptor = image_descriptor(scan_image)
    if scan_descriptor is None:
        return {"profile": None, "score": 0.0, "reason": "scan_image_not_readable", "candidates": []}

    candidates = []
    for profile in state["profiles"]:
        if not profile.get("isSearchable", True):
            continue
        best_score = 0.0
        image_count = 0
        for source in profile_image_sources(profile):
            image = decode_image_data(source)
            if image is None:
                continue
            descriptor = image_descriptor(image)
            if descriptor is None:
                continue
            image_count += 1
            best_score = max(best_score, descriptor_similarity(scan_descriptor, descriptor))
        if image_count:
            candidates.append(
                {
                    "profile": profile,
                    "profileId": profile.get("id"),
                    "name": profile.get("name", ""),
                    "score": round(best_score, 4),
                    "imageCount": image_count,
                }
            )

    candidates.sort(key=lambda item: item["score"], reverse=True)
    public_candidates = [
        {
            "profileId": item["profileId"],
            "name": item["name"],
            "score": item["score"],
            "imageCount": item["imageCount"],
        }
        for item in candidates[:5]
    ]
    if not candidates:
        return {"profile": None, "score": 0.0, "reason": "no_enrolled_images", "candidates": []}

    best = candidates[0]
    runner_up_score = candidates[1]["score"] if len(candidates) > 1 else 0.0
    margin = best["score"] - runner_up_score
    if best["score"] < MATCH_THRESHOLD:
        reason = "below_match_threshold"
        profile = None
    elif len(candidates) > 1 and margin < MIN_MATCH_MARGIN:
        reason = "ambiguous_match"
        profile = None
    else:
        reason = "matched"
        profile = best["profile"]

    return {
        "profile": profile,
        "score": best["score"],
        "reason": reason,
        "candidates": public_candidates,
    }


class FindUHandler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT), **kwargs)

    def end_headers(self):
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type")
        super().end_headers()

    def do_OPTIONS(self):
        self.send_response(204)
        self.end_headers()

    def do_GET(self):
        path = urlparse(self.path).path
        if path == "/api/state":
            self.respond_json(load_state())
            return
        if path == "/api/profiles":
            self.respond_json({"profiles": load_state()["profiles"]})
            return
        super().do_GET()

    def do_POST(self):
        path = urlparse(self.path).path
        if path == "/api/state":
            payload = self.read_json()
            state = {
                "profiles": [normalize_profile(item) for item in payload.get("profiles", [])],
                "scans": payload.get("scans", []),
            }
            save_state(state)
            self.respond_json(state)
            return
        if path == "/api/profiles":
            payload = normalize_profile(self.read_json())
            state = load_state()
            index = next((i for i, item in enumerate(state["profiles"]) if item["id"] == payload["id"]), -1)
            if index >= 0:
                payload["createdAt"] = state["profiles"][index].get("createdAt", payload["createdAt"])
                state["profiles"][index] = payload
            else:
                state["profiles"].insert(0, payload)
            save_state(state)
            self.respond_json(payload)
            return
        if path == "/api/scan":
            payload = self.read_json()
            state = load_state()
            match = find_best_match(state, payload.get("imageData"))
            profile = match["profile"]
            scan = {
                "id": str(uuid4()),
                "success": profile is not None,
                "profileId": profile.get("id") if profile else None,
                "confidence": match["score"] if profile else 0,
                "reason": match["reason"],
                "createdAt": now_iso(),
            }
            state["scans"].insert(0, scan)
            save_state(state)
            self.respond_json(
                {
                    "matched": profile is not None,
                    "confidence": scan["confidence"],
                    "profile": profile,
                    "reason": match["reason"],
                    "candidates": match["candidates"],
                }
            )
            return
        self.send_error(404)

    def do_DELETE(self):
        path = urlparse(self.path).path
        if path.startswith("/api/profiles/"):
            profile_id = path.rsplit("/", 1)[-1]
            state = load_state()
            state["profiles"] = [item for item in state["profiles"] if item.get("id") != profile_id]
            save_state(state)
            self.respond_json({"ok": True})
            return
        self.send_error(404)

    def read_json(self) -> dict:
        length = int(self.headers.get("Content-Length", "0"))
        if length == 0:
            return {}
        raw = self.rfile.read(length).decode("utf-8")
        return json.loads(raw)

    def respond_json(self, data: dict):
        body = json.dumps(data).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    server = ThreadingHTTPServer(("127.0.0.1", 8090), FindUHandler)
    print("FindU admin/API server running at http://127.0.0.1:8090/")
    server.serve_forever()

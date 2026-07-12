# FindU Backend

Django + Django REST Framework backend for the FindU app — face recognition API, admin panel, and analytics.

---

## Disk Budget (fits in 512 MB free quota)

| Component | Size |
|-----------|------|
| `buffalo_sc` InsightFace model | ~50 MB |
| pip packages (onnxruntime, opencv, etc.) | ~200 MB |
| Project code + static files | ~10 MB |
| **Total** | **~260 MB ✓** |

> `buffalo_sc` is the compact InsightFace model (~50 MB) with MobileNet backbone.
> It uses the same ArcFace recognition pipeline as `buffalo_l` but is 6× smaller.

---

## Deploying to PythonAnywhere (Free Plan)

> The free plan blocks outbound internet at runtime, so InsightFace **cannot download
> model weights automatically**. You must download them locally and upload them first.

### Step 0 — Download model on your LOCAL machine (Windows)

```powershell
# In your project directory
pip install insightface onnxruntime
python backend/download_model.py
```

This creates `backend/insightface_models/models/buffalo_sc/` (~50 MB).

### Step 1 — Zip and upload the model

```powershell
# Zip the models folder
Compress-Archive -Path backend\insightface_models\models -DestinationPath buffalo_sc.zip
```

Then:
1. Go to [pythonanywhere.com](https://www.pythonanywhere.com) → **Files** tab
2. Navigate to `/home/YOUR_USERNAME/`
3. Upload `buffalo_sc.zip`

### Step 2 — Upload your code

In a **PythonAnywhere Bash console**:

```bash
# Option A: git clone (recommended)
git clone https://github.com/YOUR_USERNAME/findu.git ~/findu

# Option B: use the Files tab to upload a ZIP of the project
```

### Step 3 — Unzip the model

```bash
# In PythonAnywhere Bash console
mkdir -p ~/.insightface
unzip ~/buffalo_sc.zip -d ~/.insightface/
# Verify:
ls ~/.insightface/models/buffalo_sc/
# Should show:  det_500m.onnx  w600k_mbf.onnx
```

### Step 4 — Run the setup script

```bash
cd ~/findu/backend
bash setup.sh YOUR_USERNAME
```

The script will:
1. Create virtualenv `findu-env` with Python 3.11
2. Install all pip packages with `--no-cache-dir` (saves disk)
3. Clear pip cache (recovers 100–150 MB)
4. Generate `DJANGO_SECRET_KEY`
5. Write `.env` with `buffalo_sc` model + `INSIGHTFACE_HOME`
6. Write WSGI config at `/var/www/YOUR_USERNAME_pythonanywhere_com_wsgi.py`
7. Run `manage.py migrate` (SQLite, creates all tables)
8. Run `manage.py collectstatic`
9. Verify model files are present

### Step 5 — Configure the Web tab

1. Go to **Web** tab → **Add new web app** → **Manual configuration** → **Python 3.11**
2. Set **Virtualenv**: `/home/YOUR_USERNAME/.virtualenvs/findu-env`
3. The **WSGI file** is already configured by setup.sh
4. Add **Static Files** mappings:

   | URL | Directory |
   |-----|-----------|
   | `/static/` | `/home/YOUR_USERNAME/findu/backend/staticfiles` |
   | `/media/` | `/home/YOUR_USERNAME/findu/backend/media` |

5. Click **Reload**

### Step 6 — Create superuser

```bash
workon findu-env
cd ~/findu/backend
python manage.py createsuperuser
```

### Step 7 — Test

```bash
# Get a token
curl -X POST https://YOUR_USERNAME.pythonanywhere.com/api/auth/login/ \
  -H "Content-Type: application/json" \
  -d '{"username": "admin", "password": "yourpassword"}'
# → {"token": "abc123", "user_id": 1, "is_admin": true}

# Scan a face
curl -X POST https://YOUR_USERNAME.pythonanywhere.com/api/scan/ \
  -H "Authorization: Token abc123" \
  -F "image=@photo.jpg"
```

---

## Free Plan Limits

| Limit | Value | Impact |
|-------|-------|--------|
| Storage | 512 MB | ✅ We use ~260 MB |
| RAM | 512 MB | ⚠️ InsightFace loads ~150 MB; total is tight but works |
| CPU seconds/day | ~100 | ⚠️ Each scan costs ~1–2 CPU seconds |
| Outbound internet | Blocked | ✅ Handled — model uploaded manually |
| Web app sleep | Sleeps after inactivity | ✅ Wakes on next request (~5s), model stays in RAM |
| Database | SQLite only | ✅ Works fine for this app |

---

## API Endpoints

| Method | URL | Auth | Description |
|--------|-----|------|-------------|
| `POST` | `/api/auth/login/` | Public | Login, returns token |
| `POST` | `/api/scan/` | Token | Face recognition scan |
| `GET` | `/api/dashboard/` | Admin token | Dashboard stats |
| `GET` | `/api/analytics/` | Admin token | Analytics |
| `GET` | `/admin/` | Session | Django Admin panel |

---

## Flutter Integration

```dart
// 1. Login — call once, store the token securely
final res = await http.post(
  Uri.parse('https://YOUR_USERNAME.pythonanywhere.com/api/auth/login/'),
  headers: {'Content-Type': 'application/json'},
  body: jsonEncode({'username': 'user', 'password': 'pass'}),
);
final token = jsonDecode(res.body)['token'];

// 2. Scan a face
final request = http.MultipartRequest(
  'POST',
  Uri.parse('https://YOUR_USERNAME.pythonanywhere.com/api/scan/'),
)
  ..headers['Authorization'] = 'Token $token'
  ..files.add(await http.MultipartFile.fromPath('image', imagePath));
final response = await request.send();
```

---

## Local Development

```sh
cd backend
python -m venv .venv
.venv\Scripts\activate       # Windows
# source .venv/bin/activate  # Mac/Linux
pip install -r requirements.txt
python manage.py migrate
python manage.py createsuperuser
python manage.py runserver
```

URLs:
- Admin: `http://127.0.0.1:8000/admin/`
- Login: `POST http://127.0.0.1:8000/api/auth/login/`
- Scan: `POST http://127.0.0.1:8000/api/scan/`

---

## Environment Variables

See [`.env.example`](.env.example) for all options. Key variables:

| Variable | Default | Description |
|----------|---------|-------------|
| `DJANGO_SECRET_KEY` | dev key | **Change in production** |
| `DJANGO_DEBUG` | `1` | Set to `0` on server |
| `DJANGO_ALLOWED_HOSTS` | `localhost,127.0.0.1` | Add your PA domain |
| `INSIGHTFACE_MODEL` | `buffalo_sc` | Model name (`buffalo_sc` or `buffalo_l`) |
| `INSIGHTFACE_HOME` | `~/.insightface` | Model weights directory |
| `FACE_MATCH_THRESHOLD` | `0.45` | Similarity threshold (0–1) |
| `MEDIA_ROOT` | `<project>/media` | Upload storage path |

# FindU

FindU is a face-based digital profile project with a simple split:

- **Mobile app:** Flutter user app for scanning faces and viewing public profiles.
- **Web admin panel:** Plain HTML/CSS/JS browser panel for adding people and enrollment images.
- **Admin/backend:** Django + Django REST Framework scaffold for profile management, analytics, and face-recognition APIs.

The Flutter app currently uses a mock recognition service so the product flow is demoable before the real Django API and InsightFace service are connected.

## Mobile App

Implemented in `lib/src`:

- User-only app. It does not create or edit profiles.
- Product home screen with logo, large **Scan Face** action, About, History, and Settings.
- Camera-style scan screen with face detection and recognition states.
- Modern profile result card with photo, name, nickname, bio, college/company, role, skills, and social links.
- No-profile result screen.
- Recent scan history.
- Demo setting to switch between matched and unmatched scans.

## Backend/Admin Scaffold

Implemented in `backend`:

- Django Admin panel for adding, editing, and deleting people.
- Profile photo and face photo uploads.
- Person profile, face photo, embedding, and scan event models.
- Admin inline upload for 5-10 face photos per person.
- Placeholder embedding generation hook on profile save.
- DRF endpoints for dashboard stats, profile management, face search, and analytics.

## Flow

```text
User opens FindU
  -> taps Scan Face
  -> mobile camera captures face
  -> image is sent to Django API
  -> face recognition compares embeddings
  -> matched profile or "No profile found"
```

## Flutter Development

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

## Backend Development

```sh
cd backend
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
python manage.py makemigrations
python manage.py migrate
python manage.py createsuperuser
python manage.py runserver
```

The real InsightFace implementation belongs in `backend/profiles/services/face_embeddings.py`.

## HTML/CSS/JS Admin Panel

Implemented in `admin_panel`:

- Dashboard metrics.
- Manage profiles.
- Add/edit person data.
- Upload profile image and 5-10 face images.
- Analytics for enrollment readiness.

Run it locally with the shared API server:

```sh
cd admin_panel
python server.py
```

Open `http://127.0.0.1:8090/`.

For a USB-connected Android phone, run this once so the app can reach the PC API:

```sh
adb reverse tcp:8090 tcp:8090
```

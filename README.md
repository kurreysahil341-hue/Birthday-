# Birthday Reminder App

Offline-first **Birthday Reminder App** by **Sahil Kurre** (`ऐप निर्माता साहिल कुर्रे`), combining a Flutter Android app (SQLite + optional AES-256-GCM notes + JSON backup/restore), a Python FastAPI backend for Render, and a companion React/Vite web preview & endpoint tester.

## Project Structure

- `main.py`, `requirements.txt` — FastAPI backend (`GET /`, `POST /api/transfer`, `GET /api/birthdays`, `POST /api/birthdays`) with env-based CORS (`ALLOWED_ORIGINS`), optional `SYNC_API_KEY` (`X-Sync-Key`), input sanitization, and privacy-safe request metrics logging.
- `flutter_app/` — Offline-first Flutter Android app:
  - `lib/config/app_config.dart` — `--dart-define` loader for HTTPS `API_BASE_URL` and optional `SYNC_API_KEY` (`X-Sync-Key`).
  - `lib/models/birthday.dart` — `Birthday` model (`id`, `name`, `date`, `note`, `synced`).
  - `lib/services/local_database.dart` — SQLite CRUD, dedup merge, and backup restore.
  - `lib/services/sync_service.dart` — HTTPS-only sync with `15s` timeout, `502`/`503`/timeout retry backoff, and `SyncStatus` reporting.
  - `lib/services/backup_service.dart` & `lib/services/secure_note_cipher.dart` — Validated JSON export/import and optional AES-256-GCM note encryption.
  - `lib/screens/` — Purple-pink Material 3 UI (`ऐप निर्माता साहिल कुर्रे`), Add/Edit form, and Backup/Restore sheet.
- `tests/test_main.py` — Backend `pytest` + `TestClient` suite.
- `.github/workflows/build-apk.yml` — Always builds debug APK (`birthday-reminder-debug-apk`); optionally builds signed release APK & AAB when keystore secrets are configured.
- `src/` — Companion React + Vite web preview & live Render endpoint tester.

## Environment Variables & Secrets

Copy `.env.example` locally for reference (never commit `.env`, `key.properties`, or `*.jks` files):

- **Render Web Service:** `PORT` (managed by Render, defaults to `8000` locally), `ALLOWED_ORIGINS` (comma-separated exact `https://` origins for Render/Vercel/Netlify; `*` rejected), `SYNC_API_KEY` (optional shared `X-Sync-Key`).
- **GitHub Actions Secrets (optional):** `API_BASE_URL` (`https://`), `SYNC_API_KEY`, `LOCAL_ENCRYPTION_KEY` (32-byte base64 key).
- **Optional Signed Release Secrets:** `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.

## Verification Commands

```bash
# Backend tests
pip install pytest httpx -r requirements.txt
pytest -v tests/test_main.py

# Flutter analysis & tests
cd flutter_app
flutter pub get
flutter analyze
flutter test

# Companion web build (publish `dist/` on Render, Vercel, or Netlify)
npm install && npm run build
```

## Documentation

- [`DEPLOYMENT.md`](DEPLOYMENT.md) — Render backend, static web hosting, `--dart-define` builds, and smoke tests.
- [`RELEASE.md`](RELEASE.md) — Keystore generation, GitHub Actions signing, privacy-safe monitoring, and rollback.
- [`RELEASE_SUMMARY.md`](RELEASE_SUMMARY.md) — Single-page release sign-off & incident playbook.

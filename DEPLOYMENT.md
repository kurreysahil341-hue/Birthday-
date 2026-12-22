# Deployment & Environment Configuration

## 1. Render Web Service (FastAPI / Uvicorn)

Create a **Web Service** on Render connected to this repository with:

- **Environment:** Python 3
- **Root Directory:** `.` (repository root containing `main.py` and `requirements.txt`)
- **Build Command:** `pip install -r requirements.txt`
- **Start Command:** `uvicorn main:app --host 0.0.0.0 --port $PORT`
- **Health Check Path:** `/`

### Render Environment Variables

Configure these in the Render dashboard (**Environment → Add Environment Variable**). Never hardcode secrets in source files or GitHub workflows.

| Variable | Required | Description |
| --- | --- | --- |
| `PORT` | Managed by Render | Defaults to `8000` when running `python main.py` locally. |
| `ALLOWED_ORIGINS` | Optional (Web only) | Comma-separated explicit origins (for example `https://app.example.com`). Wildcard `*` is rejected by `main.py`. |
| `SYNC_API_KEY` | Optional | Shared secret checked via constant-time `X-Sync-Key` comparison on `/api/transfer` and `/api/birthdays`. Leave unset to keep routes open during initial testing. |

---

## 2. Flutter Build Configuration (`--dart-define`)

The Flutter app lives in `flutter_app/` and enforces HTTPS-only URLs via `lib/config/app_config.dart` (`http://` is rejected).

### Local Debug APK

```bash
cd flutter_app
flutter pub get
flutter build apk --debug \
  --dart-define=API_BASE_URL=https://YOUR-RENDER-SERVICE.onrender.com
```

With optional sync key and local AES-256-GCM note encryption (32-byte base64 key):

```bash
flutter build apk --debug \
  --dart-define=API_BASE_URL=https://YOUR-RENDER-SERVICE.onrender.com \
  --dart-define=SYNC_API_KEY=YOUR_RENDER_SYNC_KEY \
  --dart-define=LOCAL_ENCRYPTION_KEY=YOUR_BASE64_32BYTE_KEY
```

### GitHub Actions (`.github/workflows/build-apk.yml`)

Add optional repository secrets under **Settings → Secrets and variables → Actions**:

- `API_BASE_URL` (HTTPS Render service URL)
- `SYNC_API_KEY` (must match Render's `SYNC_API_KEY`, if enabled)
- `LOCAL_ENCRYPTION_KEY` (optional base64 32-byte key for SQLite note encryption)

Artifacts uploaded by the workflow:
- Always: **`birthday-reminder-debug-apk`** (`app-debug.apk`)
- Only when all 4 `ANDROID_KEYSTORE_*` / `ANDROID_KEY_*` secrets exist: **`birthday-reminder-release-apk`** (`app-release.apk`) and **`birthday-reminder-release-aab`** (`app-release.aab`)

The workflow still succeeds cleanly when no secrets are configured (the app runs offline-first until `API_BASE_URL` is provided).

To temporarily enable the on-screen sync verification banner during testing:

```bash
flutter build apk --debug \
  --dart-define=API_BASE_URL=https://YOUR-RENDER-SERVICE.onrender.com \
  --dart-define=ENABLE_SYNC_CHECKLIST=true
```

---

## 2b. Companion Static Web Hosting (Render / Vercel / Netlify)

Deploy the repository's React/Vite companion preview & endpoint tester as a static site:

- **Build Command:** `npm install && npm run build`
- **Publish / Output Directory:** `dist`
- **CORS Setup:** Copy the live `https://` site URL into your Render backend's **`ALLOWED_ORIGINS`** env var (comma-separated for multiple domains; wildcard `*` is rejected).
- **Protected Routes Note:** If `SYNC_API_KEY` is enabled on Render, the browser tester intentionally omits API-key input fields and displays an HTTP `401` notice — verify protected routes via `curl -H "X-Sync-Key: ..."` or the Flutter app.

---

## 3. Post-Deploy Smoke Test Checklist

Replace `https://YOUR-RENDER-SERVICE.onrender.com` with your live Render URL. If `SYNC_API_KEY` is set, include `-H "X-Sync-Key: $SYNC_API_KEY"`.

1. **Health check (`GET /`)**
   ```bash
   curl -i https://YOUR-RENDER-SERVICE.onrender.com/
   ```
   Confirm HTTP `200` and exact body: `{"status":"online","app":"Birthday Reminder App","creator":"Sahil Kurre"}`.

2. **Add & list birthdays (`POST /api/birthdays`, `GET /api/birthdays`)**
   ```bash
   curl -i -X POST https://YOUR-RENDER-SERVICE.onrender.com/api/birthdays \
     -H "Content-Type: application/json" \
     -d '{"name":"Aarav Patel","date":"1998-05-14","note":"Smoke test"}'
   curl -i https://YOUR-RENDER-SERVICE.onrender.com/api/birthdays
   ```
   Confirm HTTP `201` on POST with a numeric `id`, and confirm GET returns the saved item.

3. **Transfer endpoint (`POST /api/transfer`)**
   ```bash
   curl -i -X POST https://YOUR-RENDER-SERVICE.onrender.com/api/transfer \
     -H "Content-Type: application/json" \
     -d '{"data":"Hello from Flutter"}'
   ```
   Confirm HTTP `200` and a JSON response containing a valid ISO-8601 `timestamp`.

4. **Offline-to-online sync without duplicates after cold start**
   - Add a birthday in the Flutter app with internet off; confirm it saves locally with `Local only` (`synced = false`).
   - Re-enable internet after the Render service goes idle (cold start) and tap **Sync**:
     - If the first request hits the 15-second timeout while Render wakes up, confirm the retry SnackBar appears without crashing and local data stays intact.
     - Tap **Sync** again once Render is awake; confirm the entry uploads, switches to `Synced`, and re-running **Sync** creates `0` duplicate local rows.

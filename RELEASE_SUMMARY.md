# Birthday Reminder App — Final Release Summary & Maintenance Playbook

**Creator / AppBar Header:** `ऐप निर्माता साहिल कुर्रे` (`Sahil Kurre`)  
**Theme:** Purple-Pink Material 3 (`#7C3AED` → `#EC4899`)  
**Architecture:** Offline-first Flutter Android (`flutter_app/`, SQLite) + FastAPI/Uvicorn backend (`main.py`, Render) + GitHub Actions CI/CD (`.github/workflows/build-apk.yml`)

---

## 1. Confirmed API Routes, Payload Contracts & Offline-First Sync Rules

### Backend Endpoints (`main.py`)

| Method & Route | Auth (`SYNC_API_KEY` if set) | Request Payload / Limits | Success Response |
| --- | --- | --- | --- |
| `GET /` | Public health probe | None | `200 OK` — exact JSON: `{"status": "online", "app": "Birthday Reminder App", "creator": "Sahil Kurre"}` |
| `POST /api/transfer` | `X-Sync-Key` header | `{"data": string}` (`1..10000` chars, control chars stripped, non-blank) | `200 OK` — `status`, `data`, `processed`, `length`, UTC ISO-8601 `timestamp` |
| `GET /api/birthdays` | `X-Sync-Key` header | None | `200 OK` — JSON array of `BirthdayItem` (`id`, `name`, `date`, `note`) |
| `POST /api/birthdays` | `X-Sync-Key` header | `name` (`1..120`), `date` (`1..64`), optional `note` (`≤500`) | `201 Created` — saved `BirthdayItem` with numeric `id` |

### Flutter Model & Storage (`flutter_app/lib/models/birthday.dart`, `local_database.dart`)
- **Fields:** `id` (`int?`), `name` (`String`), `date` (`String`), `note` (`String?`), `synced` (`bool`, default `false`).
- **Offline-first rule:** Add/Edit/Delete always writes to local SQLite first with `synced = false` (never blocked by network state).
- **Sync flow (`sync_service.dart`):**
  1. Uploads unsynced rows via `POST /api/birthdays` and marks each `synced = true` only on HTTP 2xx.
  2. Fetches `GET /api/birthdays` and merges locally using `LocalDatabase.birthdayDedupKey(name, date)` to prevent duplicates.
  3. **Cold-start resilience:** `15s` request timeout, `maxRetries = 2`, exponential backoff (`2s`, `4s`) on `502`, `503`, or `TimeoutException`.
  4. **Status states:** `Idle`, `Offline/Saved Locally`, `Server Waking Up (Retrying)`, `Synced`.
- **Config & readiness (`app_config.dart`):** Reads `API_BASE_URL` (HTTPS-only) and optional `SYNC_API_KEY` (`X-Sync-Key`) from `--dart-define`, exposing offline/online readiness labels without revealing the key.
- **Note encryption (optional):** AES-256-GCM via `secure_note_cipher.dart` when `LOCAL_ENCRYPTION_KEY` is provided at build time; plain pass-through when unset. `Birthday.copyWith(clearNote: true)` prevents stale notes or unreadable ciphertext leaks.
- **Offline backup (`backup_service.dart`, `backup_sheet.dart`):** Clipboard JSON export (`version: 1`, optional AES-256-GCM encrypted notes when key is set) and validated import (`maxBackupBytes = 500000`, `maxRecords = 1000`, control-char stripping, deduplication, always restores with `synced = false`). `HomeScreen` switches status to `Offline/Saved Locally` only when `importedCount > 0`.
- **Storage note:** Render backend uses a thread-locked in-memory `birthdays` list that resets on service restart; SQLite on the device remains the persistent source of truth.

---

## 2. Environment Variable & Secret-Hygiene Checklist

- [ ] **No hardcoded secrets:** Zero API keys, tokens, keystore passwords, or credentials in Dart, Python, YAML, or web source files.
- [ ] **Git exclusions (`.gitignore`):** `.env*` (except `.env.example`), `key.properties`, `*.jks`, `*.keystore`, `*.db`, `*.db-journal`, `*.sqlite`, Python caches, and Flutter build outputs are excluded.
- [ ] **HTTPS-only transport:** `SyncService` rejects clear-text `http://` URLs and requires `https://` for `API_BASE_URL`.
- [ ] **CORS locked down:** `ALLOWED_ORIGINS` accepts explicit origins only; wildcard `*` is stripped/rejected by `main.py` (`allow_credentials=False`).
- [ ] **Constant-time auth:** Optional `SYNC_API_KEY` checked with `hmac.compare_digest` on `/api/birthdays` and `/api/transfer`.
- [ ] **Privacy-safe logs:** `record_non_sensitive_metrics` logs only `method`, `path`, `status`, `duration_ms`, and aggregate counters (`total`, `err_4xx`, `err_5xx`, `slow`) — never bodies, birthday fields, transfer payloads, or `X-Sync-Key`.
- [ ] **Error masking:** Unhandled exceptions return generic `{"detail": "Internal server error."}` (no stack traces).

| Scope | Variable / Secret | Required | Purpose |
| --- | --- | --- | --- |
| Render | `PORT` | Managed by Render | Defaults to `8000` locally |
| Render | `ALLOWED_ORIGINS` | Optional (Web) | Comma-separated origins (no `*`) |
| Render | `SYNC_API_KEY` | Optional | Shared key for `X-Sync-Key` auth |
| Flutter / CI | `API_BASE_URL` | Optional (Sync) | HTTPS Render base URL (`--dart-define`) |
| Flutter / CI | `SYNC_API_KEY` | Optional | Must match Render `SYNC_API_KEY` |
| Flutter / CI | `LOCAL_ENCRYPTION_KEY` | Optional | 32-byte base64 key for AES-256-GCM notes |
| Flutter / CI | `ENABLE_SYNC_CHECKLIST` | Optional (Debug) | Set `true` only to show debug checklist banner |
| GitHub Actions | `ANDROID_KEYSTORE_BASE64` | Optional (Release) | Base64 upload keystore |
| GitHub Actions | `ANDROID_KEYSTORE_PASSWORD` | Optional (Release) | Keystore store password |
| GitHub Actions | `ANDROID_KEY_ALIAS` | Optional (Release) | Key alias |
| GitHub Actions | `ANDROID_KEY_PASSWORD` | Optional (Release) | Key alias password |

---

## 3. Verification & GitHub Actions Steps

1. **Backend tests (`pytest`):**
   ```bash
   pip install pytest httpx -r requirements.txt
   pytest -v tests/test_main.py
   ```
   Verifies `GET /` health JSON, CORS restriction (no `*`), `POST /api/transfer` UTC timestamp & payload validation, `GET`/`POST /api/birthdays` limits & sanitization, optional `X-Sync-Key` enforcement, traceback masking, and privacy-safe metrics logging.
2. **Flutter static analysis & tests:**
   ```bash
   cd flutter_app
   flutter pub get
   flutter analyze
   flutter test
   ```
   Verifies lint rules (`analysis_options.yaml`), `Birthday` model (`clearNote` + leap-year countdowns), dedup keys, `AppConfig` readiness, HTTPS-only rejection, `X-Sync-Key` forwarding, AES-256-GCM cipher & encrypted JSON backup round-trip, `MockClient` 502/503/timeout retry backoff, and AppBar title `"ऐप निर्माता साहिल कुर्रे"` with status labels.
3. **Debug APK job (`build-debug-apk` in `.github/workflows/build-apk.yml`):**
   Runs on every push to `main` and `workflow_dispatch`; sets up Java 17 & Flutter stable, ensures Android platform files exist, passes configured `--dart-define` secrets, runs `flutter build apk --debug`, and uploads `birthday-reminder-debug-apk`.
4. **Optional signed release job (`build-release-signed` in `.github/workflows/build-apk.yml`):**
   Runs **only** when all four `ANDROID_KEYSTORE_*` / `ANDROID_KEY_*` secrets are present (skips cleanly otherwise so debug builds never break); decodes keystore into `$RUNNER_TEMP` (whitespace-safe), writes `flutter_app/android/key.properties`, patches Gradle release signing if needed, builds signed `app-release.apk` and `app-release.aab`, uploads `birthday-reminder-release-apk` and `birthday-reminder-release-aab`, and deletes temporary signing files in an `if: always()` step.
5. **Static web companion (Render / Vercel / Netlify):**
   Build with `npm install && npm run build`, publish `dist`, and add the live `https://` origin to Render's `ALLOWED_ORIGINS` (no `*`). When `SYNC_API_KEY` is enabled, `EndpointTester.tsx` surfaces HTTP `401` notices without exposing key inputs in the UI.

---

## 4. Rollback & Incident-Response Playbook

### A. Render Cold Starts, 502/503, or Timeouts
1. Confirm the app keeps all user edits safely in local SQLite (`Offline/Saved Locally`, `synced = false`) with no crashes.
2. Wait 15–30 seconds and tap **Sync** again (client auto-retries twice with `2s`/`4s` backoff on `502`/`503`/timeout).
3. Inspect **Render Dashboard → Logs** for `slow` (`duration_ms >= 2000.0`), `err_5xx`, or `401` (`SYNC_API_KEY` mismatch).
4. If a new backend deploy caused sustained `err_5xx`, open **Render Dashboard → Deploys** and roll back to the last green deploy, then re-check `GET /`.

### B. Bad Android APK / AAB Release
1. Pause direct sharing or Play Console staged rollout immediately.
2. Warn users **not to uninstall** before exporting their offline JSON via the in-app **Backup** sheet (local SQLite data stays safe on-device until uninstall).
3. Revert the offending commit (`git revert <sha>`) or push a hotfix to `main`.
4. Bump `version:` in `flutter_app/pubspec.yaml` (`versionName+versionCode`), confirm `build-debug-apk` and `build-release-signed` are green, and republish.

### C. Corrupted or Rejected Local JSON Backup
1. Do not clear app storage; existing SQLite rows remain untouched because `BackupService.parseAndValidateJson` validates strictly before inserting.
2. Check rejection details: must be valid JSON (top-level array or `{"birthdays": [...]}`), `≤ 500000` bytes, `≤ 1000` records, non-empty `name` (`≤ 120`) and `date` (`≤ 64`), and `note` (`≤ 500`).
3. Remove malformed entries or re-export a clean backup from another working device.
4. Re-import; duplicates are automatically skipped and restored items enter with `synced = false` ready for the next manual **Sync**.

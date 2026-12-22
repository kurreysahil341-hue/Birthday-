# Birthday Reminder App — Release Signing, Monitoring & Rollback Guide

Creator: **Sahil Kurre** (`ऐप निर्माता साहिल कुर्रे`)

This guide covers safe Android release signing (APK & AAB), privacy-safe Render log monitoring, and incident rollback steps without committing secrets to Git.

---

## 1. Generate a Local Upload Keystore (One-Time)

Run locally on your machine (never inside the repository):

```bash
keytool -genkey -v -keystore ~/upload-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias upload
```

Store a secure offline backup of `upload-keystore.jks` and its passwords. Losing it prevents publishing updates under the same Android package signature.

### Local `key.properties` Setup

Copy the empty template and fill it in locally:

```bash
cp flutter_app/android/key.properties.example flutter_app/android/key.properties
```

Both `key.properties` and `*.jks` / `*.keystore` are excluded by `.gitignore`. Never commit them.

---

## 2. GitHub Actions Secrets for Optional Release Signing

The workflow in `.github/workflows/build-apk.yml` keeps `build-debug-apk` running unconditionally and adds a separate `build-release-signed` job that runs **only** when all four signing secrets exist:

| Secret Name | Purpose |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Base64 output of `base64 -w 0 ~/upload-keystore.jks` (macOS: `base64 -i ~/upload-keystore.jks \| tr -d '\n'`) |
| `ANDROID_KEYSTORE_PASSWORD` | Store password for the upload keystore |
| `ANDROID_KEY_ALIAS` | Key alias (e.g., `upload`) |
| `ANDROID_KEY_PASSWORD` | Password for the key alias |

Optional runtime `--dart-define` secrets reused from `DEPLOYMENT.md`:
- `API_BASE_URL` (HTTPS Render URL)
- `SYNC_API_KEY` (must match Render `SYNC_API_KEY`)
- `LOCAL_ENCRYPTION_KEY` (32-byte base64 AES-256-GCM key)

Temporary signing files (`$RUNNER_TEMP/upload-keystore.jks` and `flutter_app/android/key.properties`) are deleted in an `if: always()` cleanup step after every run.

Artifacts: **`birthday-reminder-debug-apk`** (always), plus **`birthday-reminder-release-apk`** and **`birthday-reminder-release-aab`** (when all 4 signing secrets are set).

---

## 3. Gradle `signingConfigs` Reference

If you commit a generated `flutter_app/android/` folder, configure `android/app/build.gradle.kts` (Kotlin DSL) or `android/app/build.gradle` (Groovy) to read `key.properties`:

### Kotlin DSL (`android/app/build.gradle.kts`)

```kotlin
import java.io.FileInputStream
import java.util.Properties

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }
    buildTypes {
        getByName("release") {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}
```

### Groovy (`android/app/build.gradle`)

```groovy
def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.withReader('UTF-8') { reader ->
        keystoreProperties.load(reader)
    }
}

android {
    signingConfigs {
        release {
            keyAlias keystoreProperties['keyAlias']
            keyPassword keystoreProperties['keyPassword']
            storeFile keystoreProperties['storeFile'] ? file(keystoreProperties['storeFile']) : null
            storePassword keystoreProperties['storePassword']
        }
    }
    buildTypes {
        release {
            signingConfig signingConfigs.release
        }
    }
}
```

---

## 4. Post-Release Monitoring (Privacy-Safe)

`main.py` emits one structured log line per HTTP request to stdout (visible in **Render Dashboard → Logs**):

```text
method=POST path=/api/birthdays status=201 duration_ms=4.12 total=12 err_4xx=1 err_5xx=0 slow=0
```

**What is never logged:** request/response bodies, birthday `name`/`date`/`note`, `POST /api/transfer` data, `X-Sync-Key`, or `ALLOWED_ORIGINS`.

### Thresholds to Watch

- **`err_5xx` increasing:** inspect recent Render deploys or unhandled exceptions; rollback immediately if sustained.
- **`err_4xx` spiking:** usually `401` (client/server `SYNC_API_KEY` mismatch) or `422` (payload validation error after an app update).
- **`slow` incrementing (`duration_ms >= 2000.0`):** indicates Render cold starts or slow responses; confirm client retry/backoff (`SyncStatus.serverWakingUp`) works smoothly.
- **Health probe:** `GET /` must always return `{"status": "online", "app": "Birthday Reminder App", "creator": "Sahil Kurre"}`.

---

## 5. Rollback & Hotfix Checklist

### Render Backend Regression
1. Open **Render Dashboard → Events / Deploys** and roll back to the last known green deploy.
2. Verify `GET /` returns HTTP 200 with the exact health JSON.
3. Confirm `ALLOWED_ORIGINS` (no wildcard `*`) and `SYNC_API_KEY` environment variables are intact.
4. Check logs for `err_5xx=0` on `GET /api/birthdays`, `POST /api/birthdays`, and `POST /api/transfer`.
5. Note: in-memory `birthdays` resets on restart — users keep all records offline in SQLite and can re-sync.

### Bad Android APK / AAB Release
1. Halt distribution / Play Console staged rollout immediately.
2. Remind affected users **not to uninstall** before using the in-app **Backup** sheet to export their offline JSON (all local SQLite records remain safe on-device).
3. Fix the issue on a branch (or `git revert` the offending commit) and push to `main`.
4. Confirm both `build-debug-apk` and `build-release-signed` pass in GitHub Actions.
5. Bump `version:` in `flutter_app/pubspec.yaml` (`versionName+versionCode`) before uploading the replacement APK/AAB.

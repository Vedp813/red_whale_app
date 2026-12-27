# Red Whale — Friend APK & Google Play Store Setup Guide

Matches the automated CI/CD setup used in `To-Done` (`ToDo-Frontend`):
- **Package ID:** `com.redwhale.app`
- **Workflow:** `.github/workflows/playstore-cicd.yml`
- **Gradle Release Signing:** `android/app/build.gradle.kts` (uses `android/key.properties` automatically when present, and falls back to debug signing for quick testing)

---

## Important One-Time Step for Google Sign-In on Android Phones

Android's native **Google Sign-In** requires your APK signing certificate's **SHA-1** fingerprint to be registered in Firebase Console (`redwhale-backend`), otherwise Android devices return `ApiException: 10 (DEVELOPER_ERROR)`:

1. Print the SHA-1 of your keystore:
   - **If sharing a quick test APK before creating an upload keystore (uses Android debug key):**
     ```bash
     keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android | grep SHA1
     ```
   - **If using your production upload keystore (`android/app/upload-keystore.jks`):**
     ```bash
     keytool -list -v -keystore android/app/upload-keystore.jks -alias upload | grep SHA1
     ```
2. Open [Firebase Console → `redwhale-backend` → Project Settings](https://console.firebase.google.com/project/redwhale-backend/settings/general) → scroll to **Your apps → Android (`com.redwhale.app`)** → click **Add fingerprint** → paste the `SHA1` line and click **Save**.
3. Download the updated **`google-services.json`** and replace `android/app/google-services.json`.
4. *(When you later publish on Google Play Console, also copy the **App signing key certificate SHA-1** from Play Console → **Setup → App signing** into Firebase Console so Play Store downloads can sign in too!)*

---

## Build & Send the `.apk` to Your Friend

Once your Render backend URL is set in `lib/config.dart`:

```bash
flutter build apk --release
```

Send `build/app/outputs/flutter-apk/app-release.apk` (or the lighter 64-bit `app-arm64-v8a-release.apk` via `flutter build apk --release --split-per-abi`) straight to your friend!

---

## Production Play Store Upload Keystore & CI/CD Secrets

1. Generate your upload keystore once inside `red_whale/`:
   ```bash
   keytool -genkey -v \
     -keystore android/app/upload-keystore.jks \
     -storetype JKS \
     -keyalg RSA \
     -keysize 2048 \
     -validity 10000 \
     -alias upload
   ```
2. Create `android/key.properties` (already `.gitignore`d):
   ```properties
   storePassword=YOUR_CHOSEN_PASSWORD
   keyPassword=YOUR_CHOSEN_PASSWORD
   keyAlias=upload
   storeFile=upload-keystore.jks
   ```
3. Add the 5 GitHub Actions secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`, `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`) in `https://github.com/Vedp813/red_whale_app` → **Settings → Secrets and variables → Actions** to enable 1-click Play Store releases.

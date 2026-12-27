/// Default Render backend URL.
/// After deploying `redwhale-backend-main` on Render, update `defaultBaseUrl` below
/// (or build with `--dart-define=API_BASE_URL=https://<your-service>.onrender.com/api/v1`).
const String defaultBaseUrl = 'https://red-whale-backend.onrender.com/api/v1';

const String baseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: defaultBaseUrl,
);

/// Web OAuth 2.0 Client ID from Firebase (`redwhale-backend` google-services.json, client_type 3).
/// Required on Android so GoogleSignIn mints an ID token for Firebase Auth.
const String googleWebClientId =
    '595215367350-8j0o21n8qdn64c7nne1lh38kidd7reik.apps.googleusercontent.com';

/// iOS OAuth 2.0 Client ID from Firebase (`redwhale-backend` GoogleService-Info.plist).
const String googleIosClientId =
    '595215367350-sao895m18ugt8baug0860kibf0fv2f61.apps.googleusercontent.com';

/// Generous timeout so Render free-tier cold wakes (~20–25s after idle) succeed smoothly.
const Duration apiTimeout = Duration(seconds: 45);

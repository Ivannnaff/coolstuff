/// Build-time switches. Defaults target the mock repository while the
/// backend in docs/API_BACKEND.md is not available yet.
///
/// Real backend build:
/// flutter build apk --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=https://domain
const bool kUseMock = bool.fromEnvironment('USE_MOCK', defaultValue: true);

const String kApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:3000',
);

/// Mock-only credentials shown on the demo login panel and activation screen.
const String kDemoPassword = 'password123';
const String kDemoOtpCode = '048213';

/// Centralised runtime config. Override per-environment at build time:
///   flutter run --dart-define=API_BASE_URL=https://api.your.com
class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:5000', // Android emulator -> host loopback
  );

  static const String socketUrl = String.fromEnvironment(
    'SOCKET_URL',
    defaultValue: 'http://10.0.2.2:5000',
  );

  /// The Google **Web** OAuth Client ID (used as serverClientId for Android sign-in).
  /// Must match GOOGLE_CLIENT_ID on the backend.
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
    defaultValue: '',
  );

  // --- TURN / STUN (matches backend .env) ---
  static const String turnUrl = String.fromEnvironment(
    'TURN_URL',
    defaultValue: 'turn:turn.yourdomain.com:3478',
  );
  static const String turnUser = String.fromEnvironment(
    'TURN_USERNAME',
    defaultValue: 'vidcalluser',
  );
  static const String turnPass = String.fromEnvironment(
    'TURN_PASSWORD',
    defaultValue: 'replace_with_strong_password',
  );
}

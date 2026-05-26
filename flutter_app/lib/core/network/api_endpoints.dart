class ApiEndpoints {
  ApiEndpoints._();

  static const authGoogle = '/api/auth/google';
  static const authFcmToken = '/api/auth/fcm-token';
  static const authLogout = '/api/auth/logout';

  static const users = '/api/users';
  static const me = '/api/users/me';

  static String history(String peerId) => '/api/messages/$peerId';
  static String markRead(String peerId) => '/api/messages/$peerId/read';
}

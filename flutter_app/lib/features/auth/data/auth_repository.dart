import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

class AuthResult {
  final String token;
  final String userId;
  final String name;
  final String email;
  final String avatar;
  const AuthResult({
    required this.token,
    required this.userId,
    required this.name,
    required this.email,
    required this.avatar,
  });
}

class AuthRepository {
  AuthRepository(this._api);
  final ApiClient _api;

  Future<AuthResult> signInWithGoogle({
    required String idToken,
    String? fcmToken,
  }) async {
    final res = await _api.post(
      ApiEndpoints.authGoogle,
      auth: false,
      body: {'idToken': idToken, if (fcmToken != null) 'fcmToken': fcmToken},
    );
    final user = res['user'] as Map<String, dynamic>;
    return AuthResult(
      token: res['token'] as String,
      userId: user['_id'].toString(),
      name: user['name']?.toString() ?? '',
      email: user['email']?.toString() ?? '',
      avatar: user['profilePicture']?.toString() ?? '',
    );
  }

  Future<void> updateFcmToken(String fcmToken) =>
      _api.post(ApiEndpoints.authFcmToken, body: {'fcmToken': fcmToken});

  Future<void> logout() => _api.post(ApiEndpoints.authLogout);
}

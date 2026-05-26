import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persists the JWT and minimal user info across restarts.
class SecureStorage {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const _kToken = 'jwt_token';
  static const _kUserId = 'user_id';
  static const _kUserName = 'user_name';
  static const _kUserEmail = 'user_email';
  static const _kUserAvatar = 'user_avatar';

  Future<void> saveAuth({
    required String token,
    required String userId,
    required String name,
    required String email,
    required String avatar,
  }) async {
    await Future.wait([
      _storage.write(key: _kToken, value: token),
      _storage.write(key: _kUserId, value: userId),
      _storage.write(key: _kUserName, value: name),
      _storage.write(key: _kUserEmail, value: email),
      _storage.write(key: _kUserAvatar, value: avatar),
    ]);
  }

  Future<String?> getToken() => _storage.read(key: _kToken);
  Future<String?> getUserId() => _storage.read(key: _kUserId);

  Future<Map<String, String?>> getUser() async {
    final values = await Future.wait([
      _storage.read(key: _kUserId),
      _storage.read(key: _kUserName),
      _storage.read(key: _kUserEmail),
      _storage.read(key: _kUserAvatar),
    ]);
    return {
      'id': values[0],
      'name': values[1],
      'email': values[2],
      'avatar': values[3],
    };
  }

  Future<void> clear() => _storage.deleteAll();
}

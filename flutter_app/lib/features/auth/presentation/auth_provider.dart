import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/config/app_config.dart';
import '../../../core/storage/secure_storage.dart';
import '../../../core/utils/logger.dart';
import '../../../services/fcm_service.dart';
import '../../../services/socket_service.dart';
import '../data/auth_repository.dart';

enum AuthStatus { unknown, signedOut, signedIn, busy }

class AuthProvider with ChangeNotifier {
  AuthProvider({
    required AuthRepository repo,
    required SecureStorage storage,
    required SocketService socket,
  })  : _repo = repo,
        _storage = storage,
        _socket = socket;

  final AuthRepository _repo;
  final SecureStorage _storage;
  final SocketService _socket;

  AuthStatus _status = AuthStatus.unknown;
  AuthStatus get status => _status;

  String? _token, _userId, _name, _email, _avatar;
  String? get token => _token;
  String? get userId => _userId;
  String? get name => _name;
  String? get email => _email;
  String? get avatar => _avatar;

  late final GoogleSignIn _google = GoogleSignIn(
    scopes: const ['email', 'profile'],
    serverClientId:
        AppConfig.googleServerClientId.isEmpty ? null : AppConfig.googleServerClientId,
  );

  /// Restore session on app start.
  Future<void> restore() async {
    final token = await _storage.getToken();
    if (token == null) {
      _status = AuthStatus.signedOut;
      notifyListeners();
      return;
    }
    final user = await _storage.getUser();
    _token = token;
    _userId = user['id'];
    _name = user['name'];
    _email = user['email'];
    _avatar = user['avatar'];
    _socket.connect(token);
    _status = AuthStatus.signedIn;
    notifyListeners();
  }

  Future<void> signInWithGoogle() async {
    _status = AuthStatus.busy;
    notifyListeners();
    try {
      final account = await _google.signIn();
      if (account == null) {
        _status = AuthStatus.signedOut;
        notifyListeners();
        return;
      }
      final auth = await account.authentication;
      if (auth.idToken == null) {
        throw StateError('Google idToken null — check serverClientId');
      }

      final fcm = await FcmService.instance.getToken();
      final result = await _repo.signInWithGoogle(idToken: auth.idToken!, fcmToken: fcm);

      await _storage.saveAuth(
        token: result.token,
        userId: result.userId,
        name: result.name,
        email: result.email,
        avatar: result.avatar,
      );
      _token = result.token;
      _userId = result.userId;
      _name = result.name;
      _email = result.email;
      _avatar = result.avatar;

      _socket.connect(result.token);
      _status = AuthStatus.signedIn;
      notifyListeners();
    } catch (e, st) {
      logE('auth', 'signIn failed', e, st);
      _status = AuthStatus.signedOut;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> signOut() async {
    try {
      await _repo.logout();
    } catch (_) {}
    try {
      await _google.signOut();
    } catch (_) {}
    await _storage.clear();
    _socket.disconnect();
    _token = _userId = _name = _email = _avatar = null;
    _status = AuthStatus.signedOut;
    notifyListeners();
  }
}

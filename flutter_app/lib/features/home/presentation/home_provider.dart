import 'dart:async';
import 'package:flutter/foundation.dart';

import '../../../services/socket_service.dart';
import '../data/user_repository.dart';

class HomeProvider with ChangeNotifier {
  HomeProvider({required UserRepository repo, required SocketService socket})
      : _repo = repo,
        _socket = socket {
    _presenceSub = _socket.onPresence.listen(_applyPresence);
  }

  final UserRepository _repo;
  final SocketService _socket;
  late final StreamSubscription _presenceSub;

  List<AppUser> _users = [];
  bool _loading = false;
  String? _error;

  List<AppUser> get users => _users;
  bool get loading => _loading;
  String? get error => _error;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _users = await _repo.listUsers();
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void _applyPresence(Map<String, dynamic> payload) {
    final userId = payload['userId']?.toString();
    final online = payload['isOnline'] == true;
    if (userId == null) return;
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx < 0) return;
    _users[idx].isOnline = online;
    if (!online) _users[idx].lastSeen = DateTime.now();
    notifyListeners();
  }

  @override
  void dispose() {
    _presenceSub.cancel();
    super.dispose();
  }
}

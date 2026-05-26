import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/utils/room_id.dart';
import '../../../services/socket_service.dart';
import '../data/message_model.dart';
import '../data/message_repository.dart';

/// Per-chat provider — instantiated when the user opens a conversation,
/// disposed when they leave. Keeps the message list (chronological: oldest→newest),
/// supports paginating older messages by scrolling to the top, and reconciles
/// optimistic sends with server responses via clientMsgId.
class ChatProvider with ChangeNotifier {
  ChatProvider({
    required MessageRepository repo,
    required SocketService socket,
    required String selfId,
    required String peerId,
  })  : _repo = repo,
        _socket = socket,
        _selfId = selfId,
        _peerId = peerId,
        _roomId = buildRoomId(selfId, peerId) {
    _messageSub = _socket.onMessage.listen(_onIncoming);
    _typingSub = _socket.onTyping.listen(_onPeerTyping);
    _readSub = _socket.onReadReceipt.listen(_onPeerRead);
  }

  final MessageRepository _repo;
  final SocketService _socket;
  final String _selfId;
  final String _peerId;
  final String _roomId;

  static const _uuid = Uuid();

  late final StreamSubscription _messageSub;
  late final StreamSubscription _typingSub;
  late final StreamSubscription _readSub;

  final List<ChatMessage> _messages = []; // chronological: oldest at [0]
  String? _nextCursor;
  bool _initialLoaded = false;
  bool _loadingOlder = false;
  bool _hasMore = true;
  bool _peerTyping = false;

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  bool get initialLoaded => _initialLoaded;
  bool get loadingOlder => _loadingOlder;
  bool get hasMore => _hasMore;
  bool get peerTyping => _peerTyping;
  String get peerId => _peerId;
  String get roomId => _roomId;

  // ---- Initial + paginated load ------------------------------------------------
  Future<void> loadInitial() async {
    if (_initialLoaded) return;
    try {
      final page = await _repo.getHistory(_peerId);
      // server returns newest-first; reverse to chronological
      _messages
        ..clear()
        ..addAll(page.messages.reversed);
      _nextCursor = page.nextCursor;
      _hasMore = page.nextCursor != null;
      _initialLoaded = true;
      // Server marks them read for us; also notify peer over socket
      _socket.emitRead(_peerId);
      unawaited(_repo.markRead(_peerId));
    } finally {
      notifyListeners();
    }
  }

  Future<void> loadOlder() async {
    if (_loadingOlder || !_hasMore || _nextCursor == null) return;
    _loadingOlder = true;
    notifyListeners();
    try {
      final page = await _repo.getHistory(_peerId, cursor: _nextCursor);
      // prepend in chronological order
      _messages.insertAll(0, page.messages.reversed);
      _nextCursor = page.nextCursor;
      _hasMore = page.nextCursor != null;
    } finally {
      _loadingOlder = false;
      notifyListeners();
    }
  }

  // ---- Send -------------------------------------------------------------------
  Future<void> send(String body) async {
    final text = body.trim();
    if (text.isEmpty) return;
    final clientId = _uuid.v4();

    // Optimistic insert
    final optimistic = ChatMessage(
      id: null,
      clientMsgId: clientId,
      roomId: _roomId,
      sender: _selfId,
      receiver: _peerId,
      body: text,
      createdAt: DateTime.now(),
      status: MessageStatus.sending,
    );
    _messages.add(optimistic);
    notifyListeners();

    try {
      final saved = await _socket.sendMessage(to: _peerId, body: text, clientMsgId: clientId);
      _reconcile(saved);
    } catch (_) {
      final idx = _messages.indexWhere((m) => m.clientMsgId == clientId);
      if (idx >= 0) {
        _messages[idx].status = MessageStatus.failed;
        notifyListeners();
      }
    }
  }

  void _reconcile(Map<String, dynamic> serverMsg) {
    final cid = serverMsg['clientMsgId']?.toString();
    final idx = cid == null ? -1 : _messages.indexWhere((m) => m.clientMsgId == cid);
    final updated = ChatMessage.fromServer(serverMsg);
    if (idx >= 0) {
      _messages[idx] = updated;
    } else {
      _messages.add(updated);
    }
    notifyListeners();
  }

  // ---- Incoming events --------------------------------------------------------
  void _onIncoming(Map<String, dynamic> payload) {
    if (payload['roomId']?.toString() != _roomId) return;
    if (payload['sender']?.toString() == _selfId) return; // our own echoes ignored
    _messages.add(ChatMessage.fromServer(payload));
    _socket.emitRead(_peerId);
    notifyListeners();
  }

  void _onPeerTyping(Map<String, dynamic> payload) {
    if (payload['from']?.toString() != _peerId) return;
    _peerTyping = payload['isTyping'] == true;
    notifyListeners();
  }

  void _onPeerRead(Map<String, dynamic> payload) {
    if (payload['by']?.toString() != _peerId) return;
    var changed = false;
    for (final m in _messages) {
      if (m.sender == _selfId && m.status != MessageStatus.read) {
        m.status = MessageStatus.read;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  void setLocalTyping(bool isTyping) => _socket.emitTyping(_peerId, isTyping);

  @override
  void dispose() {
    _messageSub.cancel();
    _typingSub.cancel();
    _readSub.cancel();
    super.dispose();
  }
}

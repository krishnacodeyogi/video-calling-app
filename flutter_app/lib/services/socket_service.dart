import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

import '../core/config/app_config.dart';
import '../core/utils/logger.dart';

/// Singleton-style realtime layer. Holds the Socket.io connection and exposes
/// typed Streams for the rest of the app to listen on. Auth is JWT-via-handshake.
class SocketService with ChangeNotifier {
  IO.Socket? _socket;
  bool _connected = false;
  bool get connected => _connected;
  IO.Socket? get raw => _socket;

  // ---- Event streams ----
  final _messages = StreamController<Map<String, dynamic>>.broadcast();
  final _typing = StreamController<Map<String, dynamic>>.broadcast();
  final _readReceipts = StreamController<Map<String, dynamic>>.broadcast();
  final _presence = StreamController<Map<String, dynamic>>.broadcast();

  // ---- WebRTC signaling streams ----
  final _incomingCall = StreamController<Map<String, dynamic>>.broadcast();
  final _callAccepted = StreamController<Map<String, dynamic>>.broadcast();
  final _callRejected = StreamController<Map<String, dynamic>>.broadcast();
  final _callEnded = StreamController<Map<String, dynamic>>.broadcast();
  final _sdp = StreamController<Map<String, dynamic>>.broadcast();
  final _ice = StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get onMessage => _messages.stream;
  Stream<Map<String, dynamic>> get onTyping => _typing.stream;
  Stream<Map<String, dynamic>> get onReadReceipt => _readReceipts.stream;
  Stream<Map<String, dynamic>> get onPresence => _presence.stream;

  Stream<Map<String, dynamic>> get onIncomingCall => _incomingCall.stream;
  Stream<Map<String, dynamic>> get onCallAccepted => _callAccepted.stream;
  Stream<Map<String, dynamic>> get onCallRejected => _callRejected.stream;
  Stream<Map<String, dynamic>> get onCallEnded => _callEnded.stream;
  Stream<Map<String, dynamic>> get onSdp => _sdp.stream;
  Stream<Map<String, dynamic>> get onIceCandidate => _ice.stream;

  void connect(String jwt) {
    if (_socket != null) {
      _socket!.auth = {'token': jwt};
      if (!_socket!.connected) _socket!.connect();
      return;
    }

    _socket = IO.io(
      AppConfig.socketUrl,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .setAuth({'token': jwt})
          .enableReconnection()
          .setReconnectionAttempts(1 << 30)
          .setReconnectionDelay(1500)
          .setReconnectionDelayMax(8000)
          .build(),
    );

    _wire();
    _socket!.connect();
  }

  void _wire() {
    final s = _socket!;
    s.onConnect((_) {
      _connected = true;
      logI('socket', 'connected');
      notifyListeners();
    });
    s.onDisconnect((_) {
      _connected = false;
      logI('socket', 'disconnected');
      notifyListeners();
    });
    s.onConnectError((e) => logE('socket', 'connect_error', e));
    s.onError((e) => logE('socket', 'error', e));

    s.on('receive_message', (d) => _messages.add(Map<String, dynamic>.from(d)));
    s.on('typing', (d) => _typing.add(Map<String, dynamic>.from(d)));
    s.on('message_read', (d) => _readReceipts.add(Map<String, dynamic>.from(d)));
    s.on('presence:update', (d) => _presence.add(Map<String, dynamic>.from(d)));

    s.on('incoming_call', (d) => _incomingCall.add(Map<String, dynamic>.from(d)));
    s.on('video_call_accepted', (d) => _callAccepted.add(Map<String, dynamic>.from(d)));
    s.on('video_call_rejected', (d) => _callRejected.add(Map<String, dynamic>.from(d)));
    s.on('video_call_ended', (d) => _callEnded.add(Map<String, dynamic>.from(d)));
    s.on('sdp_exchange', (d) => _sdp.add(Map<String, dynamic>.from(d)));
    s.on('ice_candidate', (d) => _ice.add(Map<String, dynamic>.from(d)));
  }

  // ---- Emitters ----

  /// Send a chat message; resolves to the server-persisted message map.
  Future<Map<String, dynamic>> sendMessage({
    required String to,
    required String body,
    required String clientMsgId,
  }) {
    final c = Completer<Map<String, dynamic>>();
    _socket?.emitWithAck(
      'send_message',
      {'to': to, 'body': body, 'clientMsgId': clientMsgId},
      ack: (resp) {
        final r = Map<String, dynamic>.from(resp ?? {});
        if (r['ok'] == true) {
          c.complete(Map<String, dynamic>.from(r['message']));
        } else {
          c.completeError(StateError(r['error']?.toString() ?? 'send failed'));
        }
      },
    );
    return c.future;
  }

  void emitTyping(String to, bool isTyping) =>
      _socket?.emit('typing', {'to': to, 'isTyping': isTyping});

  void emitRead(String peerId) => _socket?.emit('message_read', {'peerId': peerId});

  // ---- Calls ----
  Future<Map<String, dynamic>> initiateCall({required String to, String callType = 'video'}) {
    final c = Completer<Map<String, dynamic>>();
    _socket?.emitWithAck(
      'video_call_initiate',
      {'to': to, 'callType': callType},
      ack: (resp) => c.complete(Map<String, dynamic>.from(resp ?? {'ok': false})),
    );
    return c.future;
  }

  void acceptCall({required String to, required String roomId}) =>
      _socket?.emit('video_call_accepted', {'to': to, 'roomId': roomId});

  void rejectCall({required String to, required String roomId, String? reason}) =>
      _socket?.emit('video_call_rejected', {'to': to, 'roomId': roomId, 'reason': reason});

  void endCall({required String to, required String roomId}) =>
      _socket?.emit('video_call_ended', {'to': to, 'roomId': roomId});

  void sendSdp({required String to, required Map<String, dynamic> sdp}) =>
      _socket?.emit('sdp_exchange', {'to': to, 'sdp': sdp});

  void sendIceCandidate({required String to, required Map<String, dynamic> candidate}) =>
      _socket?.emit('ice_candidate', {'to': to, 'candidate': candidate});

  void disconnect() {
    _socket?.dispose();
    _socket = null;
    _connected = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _messages.close();
    _typing.close();
    _readReceipts.close();
    _presence.close();
    _incomingCall.close();
    _callAccepted.close();
    _callRejected.close();
    _callEnded.close();
    _sdp.close();
    _ice.close();
    _socket?.dispose();
    super.dispose();
  }
}

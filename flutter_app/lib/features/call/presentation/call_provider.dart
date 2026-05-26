import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/utils/logger.dart';
import '../../../core/utils/room_id.dart';
import '../../../services/call_service.dart';
import '../../../services/socket_service.dart';
import '../../../services/webrtc_service.dart';
import '../../home/data/user_repository.dart';

/// Coordinates outgoing and incoming call flows across screens.
/// One CallProvider per app session — owns nothing about the actual peer
/// connection (that lives in WebRtcService) but mediates UI routing.
class CallProvider with ChangeNotifier {
  CallProvider({
    required SocketService socket,
    required WebRtcService rtc,
    required String selfId,
  })  : _socket = socket,
        _rtc = rtc,
        _selfId = selfId {
    _subscribe();
  }

  final SocketService _socket;
  final WebRtcService _rtc;
  String _selfId;

  /// Called by the ProxyProvider once the user signs in / session restores.
  void setSelfId(String id) {
    if (id.isEmpty || id == _selfId) return;
    _selfId = id;
  }

  final List<StreamSubscription> _subs = [];

  // Pending incoming-call metadata (so we can answer after callkit accept).
  String? _incomingFrom;
  String? _incomingRoomId;
  String? _incomingName;
  String? _incomingAvatar;

  String? get incomingFrom => _incomingFrom;
  String? get incomingName => _incomingName;
  String? get incomingAvatar => _incomingAvatar;
  WebRtcService get rtc => _rtc;

  // Navigator key so we can route from non-widget contexts (FCM, callkit).
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  void _subscribe() {
    _subs.add(_socket.onIncomingCall.listen(_handleIncomingCallSocket));
    _subs.add(_socket.onCallAccepted.listen(_handlePeerAccepted));
    _subs.add(_socket.onCallRejected.listen((_) => _closeCallScreens()));
    _subs.add(_socket.onCallEnded.listen((_) => _closeCallScreens()));

    _subs.add(CallService.instance.onAccepted.listen(_handleCallkitAccepted));
    _subs.add(CallService.instance.onDeclined.listen(_handleCallkitDeclined));
    _subs.add(CallService.instance.onEnded.listen((_) => _hangUp(notifyPeer: true)));
    _subs.add(CallService.instance.onTimedOut.listen((_) => _handleCallkitTimeout()));
  }

  // ===========================================================================
  // OUTGOING
  // ===========================================================================

  Future<void> startOutgoing(BuildContext context, AppUser peer) async {
    if (!await _ensurePermissions(context)) return;

    final roomId = buildRoomId(_selfId, peer.id);
    final ack = await _socket.initiateCall(to: peer.id, callType: 'video');
    if (ack['ok'] != true) {
      _toast(context, 'Couldn’t reach ${peer.name}: ${ack['error'] ?? 'unknown'}');
      return;
    }

    // Build the offer + send via signaling
    await _rtc.startCall(peerId: peer.id, roomId: roomId);

    if (!context.mounted) return;
    Navigator.of(context).pushNamed('/call', arguments: {
      'peer': peer,
      'direction': 'outgoing',
    });
  }

  void _handlePeerAccepted(Map<String, dynamic> payload) {
    // Nothing extra to do — once SDP answer arrives the WebRtcService will
    // transition to connecting → connected on its own.
    logI('call', 'peer accepted: $payload');
  }

  // ===========================================================================
  // INCOMING (socket path — app is foregrounded)
  // ===========================================================================

  Future<void> _handleIncomingCallSocket(Map<String, dynamic> payload) async {
    final from = payload['from']?.toString();
    final info = Map<String, dynamic>.from(payload['callerInfo'] ?? {});
    final roomId = payload['roomId']?.toString();
    if (from == null || roomId == null) return;

    _incomingFrom = from;
    _incomingRoomId = roomId;
    _incomingName = info['name']?.toString() ?? 'Unknown';
    _incomingAvatar = info['profilePicture']?.toString() ?? '';
    notifyListeners();

    // Always show callkit so the UX is identical to the FCM-driven path.
    await CallService.showIncoming(
      callerId: from,
      callerName: _incomingName!,
      callerAvatar: _incomingAvatar!,
      roomId: roomId,
      callType: payload['callType']?.toString() ?? 'video',
    );
  }

  // ===========================================================================
  // INCOMING (callkit accepted — comes from socket OR FCM)
  // ===========================================================================

  Future<void> _handleCallkitAccepted(CallEventData data) async {
    // Hydrate from event in case we came from FCM (no socket-side metadata yet).
    _incomingFrom ??= data.callerId;
    _incomingRoomId ??= data.roomId;
    _incomingName ??= data.callerName;
    _incomingAvatar ??= data.callerAvatar;

    if (_incomingFrom == null || _incomingRoomId == null) return;

    final peer = AppUser(
      id: _incomingFrom!,
      name: _incomingName ?? 'Unknown',
      email: '',
      avatar: _incomingAvatar ?? '',
      isOnline: true,
    );

    await _rtc.prepareIncoming(peerId: peer.id, roomId: _incomingRoomId!);
    _socket.acceptCall(to: peer.id, roomId: _incomingRoomId!);

    final nav = navigatorKey.currentState;
    nav?.pushNamed('/call', arguments: {'peer': peer, 'direction': 'incoming'});
  }

  void _handleCallkitDeclined(CallEventData data) {
    if (_incomingFrom != null && _incomingRoomId != null) {
      _socket.rejectCall(to: _incomingFrom!, roomId: _incomingRoomId!, reason: 'declined');
    }
    _clearIncoming();
  }

  void _handleCallkitTimeout() {
    if (_incomingFrom != null && _incomingRoomId != null) {
      _socket.rejectCall(to: _incomingFrom!, roomId: _incomingRoomId!, reason: 'missed');
    }
    _clearIncoming();
  }

  // ===========================================================================
  // SHARED
  // ===========================================================================

  Future<void> _hangUp({bool notifyPeer = true}) async {
    await _rtc.hangUp(notifyPeer: notifyPeer);
    _clearIncoming();
    _closeCallScreens();
  }

  Future<void> hangUpFromUi() => _hangUp(notifyPeer: true);

  void _closeCallScreens() {
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    // Pop back to whatever was below /call.
    nav.popUntil((route) {
      final n = route.settings.name;
      return n != '/call';
    });
  }

  void _clearIncoming() {
    _incomingFrom = null;
    _incomingRoomId = null;
    _incomingName = null;
    _incomingAvatar = null;
    notifyListeners();
  }

  Future<bool> _ensurePermissions(BuildContext context) async {
    final statuses = await [Permission.camera, Permission.microphone].request();
    final ok = statuses.values.every((s) => s.isGranted);
    if (!ok && context.mounted) {
      _toast(context, 'Camera & microphone permissions are required for video calls.');
    }
    return ok;
  }

  void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }
}

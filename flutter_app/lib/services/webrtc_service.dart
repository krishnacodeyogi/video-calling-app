import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../core/config/ice_servers.dart';
import '../core/utils/logger.dart';
import 'socket_service.dart';

enum CallDirection { outgoing, incoming }
enum CallState { idle, ringing, connecting, connected, ended, failed }

/// Owns one RTCPeerConnection at a time. Caller and callee both go through this.
///
/// Lifecycle:
///   startCall(peerId)            -> creates pc, getUserMedia, createOffer, send via socket
///   onSdpAnswer(answer)          -> setRemoteDescription
///   answerIncoming(peerId, off)  -> creates pc, getUserMedia, setRemote, createAnswer, send
///   addRemoteIce(candidate)      -> queued until remoteDescription is set
///   hangUp()                     -> close, dispose, fire callback
class WebRtcService with ChangeNotifier {
  WebRtcService(this._socket) {
    _wireSocket();
  }

  final SocketService _socket;
  late final List<StreamSubscription> _subs = [];

  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  MediaStream? _remoteStream;

  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();
  bool _renderersInitialised = false;

  // Caller bookkeeping
  String? _peerId; // the OTHER user
  String? _roomId;
  CallDirection _direction = CallDirection.outgoing;
  CallState _state = CallState.idle;

  bool _micEnabled = true;
  bool _camEnabled = true;
  bool _frontCamera = true;

  // ICE candidates that arrive before remoteDescription is set
  final List<RTCIceCandidate> _pendingRemoteIce = [];

  CallState get state => _state;
  CallDirection get direction => _direction;
  String? get peerId => _peerId;
  String? get roomId => _roomId;
  bool get micEnabled => _micEnabled;
  bool get camEnabled => _camEnabled;
  bool get usingFrontCamera => _frontCamera;

  // ---------------------------------------------------------------- lifecycle
  Future<void> _ensureRenderers() async {
    if (_renderersInitialised) return;
    await localRenderer.initialize();
    await remoteRenderer.initialize();
    _renderersInitialised = true;
  }

  void _wireSocket() {
    _subs.add(_socket.onSdp.listen(_onRemoteSdp));
    _subs.add(_socket.onIceCandidate.listen(_onRemoteIce));
    _subs.add(_socket.onCallEnded.listen((_) => _teardown(CallState.ended)));
    _subs.add(_socket.onCallRejected.listen((_) => _teardown(CallState.ended)));
  }

  Future<void> _createPeerConnection() async {
    final pc = await createPeerConnection(IceServers.config, {});
    _pc = pc;

    pc.onIceCandidate = (cand) {
      if (cand.candidate == null || _peerId == null) return;
      _socket.sendIceCandidate(
        to: _peerId!,
        candidate: {
          'candidate': cand.candidate,
          'sdpMid': cand.sdpMid,
          'sdpMLineIndex': cand.sdpMLineIndex,
        },
      );
    };

    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams.first;
        remoteRenderer.srcObject = _remoteStream;
        notifyListeners();
      }
    };

    pc.onConnectionState = (s) {
      logI('webrtc', 'connection state: $s');
      if (s == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        _setState(CallState.connected);
      } else if (s == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        _setState(CallState.failed);
      }
    };
  }

  Future<void> _getUserMedia() async {
    _localStream = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': {
        'facingMode': _frontCamera ? 'user' : 'environment',
        'width': {'ideal': 1280},
        'height': {'ideal': 720},
        'frameRate': {'ideal': 30},
      },
    });
    localRenderer.srcObject = _localStream;
    for (final track in _localStream!.getTracks()) {
      await _pc!.addTrack(track, _localStream!);
    }
  }

  // ---------------------------------------------------------------- public API

  /// Outgoing call: builds offer and sends it.
  Future<void> startCall({required String peerId, required String roomId}) async {
    await _ensureRenderers();
    _direction = CallDirection.outgoing;
    _peerId = peerId;
    _roomId = roomId;
    _setState(CallState.connecting);

    await _createPeerConnection();
    await _getUserMedia();

    final offer = await _pc!.createOffer({'offerToReceiveAudio': 1, 'offerToReceiveVideo': 1});
    await _pc!.setLocalDescription(offer);
    _socket.sendSdp(to: peerId, sdp: {'type': offer.type, 'sdp': offer.sdp});
  }

  /// Incoming call: prepare local media but don't create the answer yet —
  /// we need the offer SDP from the caller first.
  Future<void> prepareIncoming({required String peerId, required String roomId}) async {
    await _ensureRenderers();
    _direction = CallDirection.incoming;
    _peerId = peerId;
    _roomId = roomId;
    _setState(CallState.ringing);

    await _createPeerConnection();
    await _getUserMedia();
  }

  // ----------------------------------------------------------- remote signals

  Future<void> _onRemoteSdp(Map<String, dynamic> payload) async {
    final from = payload['from']?.toString();
    final sdpMap = Map<String, dynamic>.from(payload['sdp']);
    if (from == null || _pc == null) return;

    final desc = RTCSessionDescription(sdpMap['sdp'], sdpMap['type']);

    if (desc.type == 'offer') {
      _peerId ??= from;
      await _pc!.setRemoteDescription(desc);
      await _drainPendingIce();
      final answer = await _pc!.createAnswer();
      await _pc!.setLocalDescription(answer);
      _socket.sendSdp(to: _peerId!, sdp: {'type': answer.type, 'sdp': answer.sdp});
      _setState(CallState.connecting);
    } else if (desc.type == 'answer') {
      await _pc!.setRemoteDescription(desc);
      await _drainPendingIce();
    }
  }

  Future<void> _onRemoteIce(Map<String, dynamic> payload) async {
    final c = Map<String, dynamic>.from(payload['candidate']);
    final ice = RTCIceCandidate(c['candidate'], c['sdpMid'], c['sdpMLineIndex']);
    if (_pc == null) return;
    final remoteSet = (await _pc!.getRemoteDescription()) != null;
    if (remoteSet) {
      await _pc!.addCandidate(ice);
    } else {
      _pendingRemoteIce.add(ice);
    }
  }

  Future<void> _drainPendingIce() async {
    for (final c in _pendingRemoteIce) {
      try {
        await _pc?.addCandidate(c);
      } catch (e) {
        logE('webrtc', 'drainIce', e);
      }
    }
    _pendingRemoteIce.clear();
  }

  // ----------------------------------------------------------- in-call controls

  Future<void> toggleMic() async {
    _micEnabled = !_micEnabled;
    for (final t in _localStream?.getAudioTracks() ?? const []) {
      t.enabled = _micEnabled;
    }
    notifyListeners();
  }

  Future<void> toggleCamera() async {
    _camEnabled = !_camEnabled;
    for (final t in _localStream?.getVideoTracks() ?? const []) {
      t.enabled = _camEnabled;
    }
    notifyListeners();
  }

  Future<void> switchCamera() async {
    final tracks = _localStream?.getVideoTracks() ?? const [];
    if (tracks.isEmpty) return;
    await Helper.switchCamera(tracks.first);
    _frontCamera = !_frontCamera;
    notifyListeners();
  }

  // ----------------------------------------------------------------- hang up

  Future<void> hangUp({bool notifyPeer = true}) async {
    if (notifyPeer && _peerId != null && _roomId != null) {
      _socket.endCall(to: _peerId!, roomId: _roomId!);
    }
    await _teardown(CallState.ended);
  }

  Future<void> _teardown(CallState terminal) async {
    try {
      for (final t in _localStream?.getTracks() ?? const []) {
        await t.stop();
      }
      await _localStream?.dispose();
      _localStream = null;
      localRenderer.srcObject = null;
      remoteRenderer.srcObject = null;
      await _pc?.close();
      _pc = null;
    } catch (e) {
      logE('webrtc', 'teardown', e);
    }
    _pendingRemoteIce.clear();
    _peerId = null;
    _roomId = null;
    _micEnabled = true;
    _camEnabled = true;
    _frontCamera = true;
    _setState(terminal);
  }

  void _setState(CallState s) {
    _state = s;
    notifyListeners();
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    localRenderer.dispose();
    remoteRenderer.dispose();
    _pc?.close();
    super.dispose();
  }
}

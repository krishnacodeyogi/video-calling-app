import 'app_config.dart';

/// ICE servers passed to RTCPeerConnection.
/// Google STUN gets us through most NATs; our own Coturn handles symmetric NAT
/// via TURN relay. In Phase 3 we'll fetch time-limited credentials from
/// /api/turn-credentials instead of shipping static creds in the binary.
class IceServers {
  static Map<String, dynamic> get config => {
        'iceServers': [
          {'urls': 'stun:stun.l.google.com:19302'},
          {
            'urls': AppConfig.turnUrl,
            'username': AppConfig.turnUser,
            'credential': AppConfig.turnPass,
          },
        ],
        // Unified-plan is the modern m-line semantic; legacy plan-b is deprecated.
        'sdpSemantics': 'unified-plan',
      };
}

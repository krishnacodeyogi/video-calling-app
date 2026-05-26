import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:uuid/uuid.dart';

import '../core/utils/logger.dart';

/// Bridges flutter_callkit_incoming events into the app.
///
/// Two responsibilities:
///   1. Show the full-screen ringer (from either an incoming socket event OR
///      an FCM data-push when the app was killed/backgrounded).
///   2. Translate user actions (accept / decline / timeout) into Streams the
///      rest of the app listens on.
class CallService {
  CallService._();
  static final CallService instance = CallService._();

  static const _uuid = Uuid();

  final _accepted = StreamController<CallEventData>.broadcast();
  final _declined = StreamController<CallEventData>.broadcast();
  final _ended = StreamController<CallEventData>.broadcast();
  final _timedOut = StreamController<CallEventData>.broadcast();

  Stream<CallEventData> get onAccepted => _accepted.stream;
  Stream<CallEventData> get onDeclined => _declined.stream;
  Stream<CallEventData> get onEnded => _ended.stream;
  Stream<CallEventData> get onTimedOut => _timedOut.stream;

  bool _listening = false;
  CallEventData? _activeCall;
  CallEventData? get activeCall => _activeCall;

  void start() {
    if (_listening) return;
    _listening = true;
    FlutterCallkitIncoming.onEvent.listen(_handle);
  }

  void _handle(CallEvent? event) {
    if (event == null) return;
    final data = _extract(event);
    logI('callkit', '${event.event} -> ${data.toMap()}');
    switch (event.event) {
      case Event.actionCallAccept:
        _activeCall = data;
        _accepted.add(data);
        break;
      case Event.actionCallDecline:
        _activeCall = null;
        _declined.add(data);
        break;
      case Event.actionCallEnded:
        _activeCall = null;
        _ended.add(data);
        break;
      case Event.actionCallTimeout:
        _activeCall = null;
        _timedOut.add(data);
        break;
      default:
        break;
    }
  }

  CallEventData _extract(CallEvent event) {
    final raw = Map<String, dynamic>.from(event.body ?? {});
    final extra = Map<String, dynamic>.from(raw['extra'] ?? {});
    return CallEventData(
      callkitId: raw['id']?.toString() ?? '',
      callerId: extra['callerId']?.toString() ?? raw['nameCaller']?.toString() ?? '',
      callerName: raw['nameCaller']?.toString() ?? 'Unknown',
      callerAvatar: raw['avatar']?.toString() ?? '',
      roomId: extra['roomId']?.toString() ?? '',
      callType: extra['callType']?.toString() ?? 'video',
    );
  }

  /// Show the full-screen incoming-call UI (works from background/killed
  /// when invoked from the FCM background isolate).
  static Future<void> showIncoming({
    required String callerId,
    required String callerName,
    required String callerAvatar,
    required String roomId,
    String callType = 'video',
  }) async {
    final id = _uuid.v4();
    final params = CallKitParams(
      id: id,
      nameCaller: callerName,
      appName: 'VidCall',
      avatar: callerAvatar,
      handle: callerId,
      type: callType == 'video' ? 1 : 0, // 0 = audio, 1 = video
      duration: 30000,
      textAccept: 'Accept',
      textDecline: 'Decline',
      missedCallNotification: const NotificationParams(
        showNotification: true,
        isShowCallback: true,
        subtitle: 'Missed call',
        callbackText: 'Call back',
      ),
      extra: {
        'callerId': callerId,
        'roomId': roomId,
        'callType': callType,
      },
      headers: {},
      android: const AndroidParams(
        isCustomNotification: true,
        isShowLogo: false,
        ringtonePath: 'system_ringtone_default',
        backgroundColor: '#0A6E6E',
        actionColor: '#22C55E',
        incomingCallNotificationChannelName: 'Incoming Calls',
        missedCallNotificationChannelName: 'Missed Calls',
        isShowFullLockedScreen: true,
      ),
      ios: const IOSParams(
        iconName: 'CallKitLogo',
        handleType: 'generic',
        supportsVideo: true,
        maximumCallGroups: 2,
        maximumCallsPerCallGroup: 1,
      ),
    );
    await FlutterCallkitIncoming.showCallkitIncoming(params);
  }

  static Future<void> endAll() => FlutterCallkitIncoming.endAllCalls();
  static Future<void> endCurrent(String id) => FlutterCallkitIncoming.endCall(id);
}

@immutable
class CallEventData {
  const CallEventData({
    required this.callkitId,
    required this.callerId,
    required this.callerName,
    required this.callerAvatar,
    required this.roomId,
    required this.callType,
  });

  final String callkitId;
  final String callerId;
  final String callerName;
  final String callerAvatar;
  final String roomId;
  final String callType;

  Map<String, dynamic> toMap() => {
        'callkitId': callkitId,
        'callerId': callerId,
        'callerName': callerName,
        'callerAvatar': callerAvatar,
        'roomId': roomId,
        'callType': callType,
      };
}

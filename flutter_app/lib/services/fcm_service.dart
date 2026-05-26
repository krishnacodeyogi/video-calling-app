import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'call_service.dart';

/// MUST be a top-level function for Android FCM background isolate.
/// Triggered when the app is in the background or killed and an FCM
/// data message arrives. We hand it straight to flutter_callkit_incoming
/// so the full-screen ringer renders even with the app fully killed.
@pragma('vm:entry-point')
Future<void> fcmBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  await _routeIncomingIfApplicable(message);
}

Future<void> _routeIncomingIfApplicable(RemoteMessage message) async {
  final data = message.data;
  if (data['type'] != 'INCOMING_CALL') return;

  await CallService.showIncoming(
    callerId: data['callerId'] ?? '',
    callerName: data['callerName'] ?? 'Unknown',
    callerAvatar: data['callerAvatar'] ?? '',
    roomId: data['roomId'] ?? '',
    callType: data['callType'] ?? 'video',
  );
}

class FcmService {
  FcmService._();
  static final FcmService instance = FcmService._();

  final _fm = FirebaseMessaging.instance;

  /// Call once after Firebase.initializeApp().
  Future<void> bootstrap() async {
    await _fm.requestPermission(alert: true, badge: true, sound: true);

    // Foreground: app is open. We still hand to callkit so the same UX
    // appears no matter the app state.
    FirebaseMessaging.onMessage.listen(_routeIncomingIfApplicable);

    // App was backgrounded and the user tapped the notification.
    FirebaseMessaging.onMessageOpenedApp.listen(_routeIncomingIfApplicable);

    // Background isolate handler (set in main.dart):
    // FirebaseMessaging.onBackgroundMessage(fcmBackgroundHandler);
  }

  Future<String?> getToken() => _fm.getToken();

  Stream<String> get onTokenRefresh => _fm.onTokenRefresh;
}

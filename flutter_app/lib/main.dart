import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/network/api_client.dart';
import 'core/storage/secure_storage.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/presentation/auth_provider.dart';
import 'features/call/presentation/call_provider.dart';
import 'features/home/presentation/home_provider.dart';
import 'features/home/data/user_repository.dart';
import 'services/call_service.dart';
import 'services/fcm_service.dart';
import 'services/socket_service.dart';
import 'services/webrtc_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp();
  // MUST be registered before runApp() so killed-state pushes can be routed.
  FirebaseMessaging.onBackgroundMessage(fcmBackgroundHandler);

  // ---- Plain instances (no DI framework, kept light) ----
  final storage = SecureStorage();
  final api = ApiClient(storage);

  final socket = SocketService();
  final rtc = WebRtcService(socket);

  final authRepo = AuthRepository(api);
  final userRepo = UserRepository(api);

  final auth = AuthProvider(repo: authRepo, storage: storage, socket: socket);

  // CallProvider needs selfId; we set it lazily once auth restores.
  // Use ChangeNotifierProxyProvider to keep it in sync.
  runApp(
    MultiProvider(
      providers: [
        Provider<SecureStorage>.value(value: storage),
        Provider<ApiClient>.value(value: api),
        ChangeNotifierProvider<SocketService>.value(value: socket),
        ChangeNotifierProvider<WebRtcService>.value(value: rtc),
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<HomeProvider>(
          create: (_) => HomeProvider(repo: userRepo, socket: socket),
        ),
        // CallProvider depends on selfId; rebuild when auth changes user id.
        ChangeNotifierProxyProvider<AuthProvider, CallProvider>(
          create: (_) => CallProvider(socket: socket, rtc: rtc, selfId: ''),
          update: (_, a, prev) {
            final cp = prev ?? CallProvider(socket: socket, rtc: rtc, selfId: a.userId ?? '');
            if (a.userId != null) cp.setSelfId(a.userId!);
            return cp;
          },
        ),
      ],
      child: const _Bootstrap(),
    ),
  );
}

class _Bootstrap extends StatefulWidget {
  const _Bootstrap();

  @override
  State<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<_Bootstrap> {
  @override
  void initState() {
    super.initState();
    _initServices();
  }

  Future<void> _initServices() async {
    await FcmService.instance.bootstrap();
    CallService.instance.start();

    // Keep server-side FCM token fresh on rotation.
    FcmService.instance.onTokenRefresh.listen((token) async {
      final auth = context.read<AuthProvider>();
      if (auth.status == AuthStatus.signedIn) {
        await AuthRepository(context.read<ApiClient>()).updateFcmToken(token);
      }
    });
  }

  @override
  Widget build(BuildContext context) => const VidCallApp();
}

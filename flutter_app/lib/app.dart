import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/presentation/auth_provider.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/call/presentation/call_provider.dart';
import 'features/call/presentation/incoming_call_screen.dart';
import 'features/call/presentation/video_call_screen.dart';
import 'features/chat/presentation/chat_screen.dart';
import 'features/home/data/user_repository.dart';
import 'features/home/presentation/home_screen.dart';

class VidCallApp extends StatelessWidget {
  const VidCallApp({super.key});

  @override
  Widget build(BuildContext context) {
    final navKey = context.read<CallProvider>().navigatorKey;

    return MaterialApp(
      title: 'VidCall',
      navigatorKey: navKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const _AuthGate(),
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case '/chat':
            final peer = settings.arguments as AppUser;
            return MaterialPageRoute(
              settings: settings,
              builder: (_) => ChatScreen(peer: peer),
            );
          case '/call':
            final args = settings.arguments as Map<String, dynamic>;
            return MaterialPageRoute(
              settings: settings,
              fullscreenDialog: true,
              builder: (_) => VideoCallScreen(
                peer: args['peer'] as AppUser,
                direction: args['direction'] as String,
              ),
            );
          case '/incoming':
            return MaterialPageRoute(
              settings: settings,
              fullscreenDialog: true,
              builder: (_) => const IncomingCallScreen(),
            );
        }
        return null;
      },
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuthProvider>().restore();
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    switch (auth.status) {
      case AuthStatus.unknown:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case AuthStatus.signedIn:
        return const HomeScreen();
      case AuthStatus.signedOut:
      case AuthStatus.busy:
        return const LoginScreen();
    }
  }
}

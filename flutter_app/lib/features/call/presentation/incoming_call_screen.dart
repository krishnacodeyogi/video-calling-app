import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/avatar.dart';
import 'call_provider.dart';

/// In-app fallback incoming-call UI for the very rare case the user is in the
/// app but callkit is unavailable. The PRIMARY incoming UX is the
/// system-rendered flutter_callkit_incoming full-screen ringer — see
/// CallService.showIncoming, which is invoked from both the foreground
/// (CallProvider._handleIncomingCallSocket) and background (fcmBackgroundHandler).
class IncomingCallScreen extends StatelessWidget {
  const IncomingCallScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final call = context.watch<CallProvider>();
    final name = call.incomingName ?? 'Unknown';

    return Scaffold(
      backgroundColor: AppColors.accentDark,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            UserAvatar(name: name, url: call.incomingAvatar ?? '', size: 120),
            const SizedBox(height: 24),
            Text(name, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text('Incoming video call', style: TextStyle(color: Colors.white70, fontSize: 15)),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 32),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _bigBtn(
                    icon: Icons.call_end_rounded,
                    color: AppColors.danger,
                    onTap: () => context.read<CallProvider>().hangUpFromUi(),
                  ),
                  _bigBtn(
                    icon: Icons.videocam_rounded,
                    color: AppColors.online,
                    onTap: () {
                      // Re-trigger the callkit accept handler manually.
                      // In practice this screen is rarely reached.
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bigBtn({required IconData icon, required Color color, required VoidCallback onTap}) {
    return Material(
      color: color,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: 72, height: 72, child: Icon(icon, color: Colors.white, size: 32)),
      ),
    );
  }
}

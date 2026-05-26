import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/avatar.dart';
import '../../../services/webrtc_service.dart';
import '../../home/data/user_repository.dart';
import 'call_provider.dart';

/// Full-screen video call:
/// - Remote video fills the entire screen.
/// - Local preview floats as a draggable PiP in the top-right corner.
/// - Floating controls: mute, camera off, switch camera, end call.
class VideoCallScreen extends StatefulWidget {
  const VideoCallScreen({super.key, required this.peer, required this.direction});

  final AppUser peer;
  final String direction; // 'outgoing' | 'incoming'

  @override
  State<VideoCallScreen> createState() => _VideoCallScreenState();
}

class _VideoCallScreenState extends State<VideoCallScreen> {
  // PiP draggable position
  Offset _pip = const Offset(16, 16);

  @override
  Widget build(BuildContext context) {
    final rtc = context.watch<WebRtcService>();
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            _buildRemote(rtc),
            _buildPip(rtc),
            _buildHeader(rtc),
            _buildControls(context, rtc),
          ],
        ),
      ),
    );
  }

  Widget _buildRemote(WebRtcService rtc) {
    final hasRemote = rtc.remoteRenderer.srcObject != null;
    if (!hasRemote) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            UserAvatar(name: widget.peer.name, url: widget.peer.avatar, size: 96),
            const SizedBox(height: 24),
            Text(
              widget.peer.name,
              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              _statusLabel(rtc.state),
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ],
        ),
      );
    }
    return Positioned.fill(
      child: RTCVideoView(
        rtc.remoteRenderer,
        objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
      ),
    );
  }

  Widget _buildPip(WebRtcService rtc) {
    if (rtc.localRenderer.srcObject == null) return const SizedBox.shrink();
    final screen = MediaQuery.of(context).size;
    const w = 110.0, h = 160.0;
    return Positioned(
      left: _pip.dx,
      top: _pip.dy,
      child: GestureDetector(
        onPanUpdate: (d) {
          setState(() {
            _pip = Offset(
              (_pip.dx + d.delta.dx).clamp(8.0, screen.width - w - 8),
              (_pip.dy + d.delta.dy).clamp(8.0, screen.height - h - 120),
            );
          });
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: w,
            height: h,
            color: Colors.black,
            child: RTCVideoView(
              rtc.localRenderer,
              mirror: rtc.usingFrontCamera,
              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(WebRtcService rtc) {
    return Positioned(
      top: 12, left: 16, right: 16,
      child: Row(
        children: [
          UserAvatar(name: widget.peer.name, url: widget.peer.avatar, size: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.peer.name,
                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                ),
                Text(
                  _statusLabel(rtc.state),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControls(BuildContext context, WebRtcService rtc) {
    return Positioned(
      left: 0, right: 0, bottom: 28,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _ctrl(
            icon: rtc.micEnabled ? Icons.mic_rounded : Icons.mic_off_rounded,
            color: rtc.micEnabled ? Colors.white24 : AppColors.danger,
            onTap: rtc.toggleMic,
          ),
          const SizedBox(width: 16),
          _ctrl(
            icon: rtc.camEnabled ? Icons.videocam_rounded : Icons.videocam_off_rounded,
            color: rtc.camEnabled ? Colors.white24 : AppColors.danger,
            onTap: rtc.toggleCamera,
          ),
          const SizedBox(width: 16),
          _ctrl(
            icon: Icons.cameraswitch_outlined,
            color: Colors.white24,
            onTap: rtc.switchCamera,
          ),
          const SizedBox(width: 16),
          _ctrl(
            icon: Icons.call_end_rounded,
            color: AppColors.danger,
            big: true,
            onTap: () => context.read<CallProvider>().hangUpFromUi(),
          ),
        ],
      ),
    );
  }

  Widget _ctrl({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    bool big = false,
  }) {
    final size = big ? 64.0 : 54.0;
    return Material(
      color: color,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size, height: size,
          child: Icon(icon, color: Colors.white, size: big ? 28 : 24),
        ),
      ),
    );
  }

  String _statusLabel(CallState s) {
    switch (s) {
      case CallState.idle: return 'Idle';
      case CallState.ringing: return widget.direction == 'incoming' ? 'Incoming…' : 'Ringing…';
      case CallState.connecting: return 'Connecting…';
      case CallState.connected: return 'Connected';
      case CallState.failed: return 'Connection failed';
      case CallState.ended: return 'Call ended';
    }
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/avatar.dart';
import '../../../services/socket_service.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../call/presentation/call_provider.dart';
import '../../home/data/user_repository.dart';
import '../data/message_repository.dart';
import 'chat_provider.dart';
import 'widgets/chat_input.dart';
import 'widgets/message_bubble.dart';

class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key, required this.peer});

  final AppUser peer;

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthProvider>();
    final selfId = auth.userId!;
    return ChangeNotifierProvider(
      create: (ctx) => ChatProvider(
        repo: MessageRepository(ctx.read<ApiClient>()),
        socket: ctx.read<SocketService>(),
        selfId: selfId,
        peerId: peer.id,
      )..loadInitial(),
      child: _ChatView(peer: peer, selfId: selfId),
    );
  }
}

class _ChatView extends StatefulWidget {
  const _ChatView({required this.peer, required this.selfId});
  final AppUser peer;
  final String selfId;

  @override
  State<_ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<_ChatView> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadOlder);
  }

  void _maybeLoadOlder() {
    // Reverse list — pixels approaching maxScrollExtent means user is scrolling
    // backward in time (toward older messages).
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 120) {
      context.read<ChatProvider>().loadOlder();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatProvider>();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            UserAvatar(name: widget.peer.name, url: widget.peer.avatar, online: widget.peer.isOnline, size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(widget.peer.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  Text(
                    chat.peerTyping
                        ? 'Typing…'
                        : lastSeenLabel(widget.peer.lastSeen, isOnline: widget.peer.isOnline),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: chat.peerTyping
                          ? AppColors.accent
                          : (widget.peer.isOnline ? AppColors.online : AppColors.textSecondary),
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.videocam_outlined, color: AppColors.accent),
            tooltip: 'Video call',
            onPressed: () => context.read<CallProvider>().startOutgoing(context, widget.peer),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _buildList(chat)),
            ChatInput(
              onSend: (txt) {
                context.read<ChatProvider>().send(txt);
                // After sending, jump to bottom (which is offset 0 because list is reversed)
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scroll.hasClients) {
                    _scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
                  }
                });
              },
              onTypingChanged: context.read<ChatProvider>().setLocalTyping,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildList(ChatProvider chat) {
    if (!chat.initialLoaded) {
      return const Center(child: CircularProgressIndicator(color: AppColors.accent));
    }
    final msgs = chat.messages; // chronological (oldest first)
    // Display newest at bottom by reversing the ListView; index 0 = newest.
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: msgs.length + (chat.loadingOlder ? 1 : 0),
      itemBuilder: (_, i) {
        if (chat.loadingOlder && i == msgs.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Center(
              child: SizedBox(
                width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accent),
              ),
            ),
          );
        }
        final msg = msgs[msgs.length - 1 - i];
        return MessageBubble(msg: msg, isMine: msg.sender == widget.selfId);
      },
    );
  }
}

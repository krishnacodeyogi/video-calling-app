import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_format.dart';
import '../../data/message_model.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({super.key, required this.msg, required this.isMine});

  final ChatMessage msg;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(16),
      topRight: const Radius.circular(16),
      bottomLeft: Radius.circular(isMine ? 16 : 4),
      bottomRight: Radius.circular(isMine ? 4 : 16),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Row(
        mainAxisAlignment: isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.78,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: isMine ? AppColors.bubbleSent : AppColors.bubbleReceived,
                  borderRadius: radius,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      msg.body,
                      style: TextStyle(
                        color: isMine ? Colors.white : AppColors.textPrimary,
                        fontSize: 14.5,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          chatTimestamp(msg.createdAt),
                          style: TextStyle(
                            fontSize: 10.5,
                            color: isMine ? Colors.white70 : AppColors.textMuted,
                          ),
                        ),
                        if (isMine) ...[
                          const SizedBox(width: 4),
                          _statusIcon(msg.status),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusIcon(MessageStatus s) {
    switch (s) {
      case MessageStatus.sending:
        return const SizedBox(
          width: 11, height: 11,
          child: CircularProgressIndicator(strokeWidth: 1.5, color: Colors.white70),
        );
      case MessageStatus.sent:
        return const Icon(Icons.check, size: 13, color: Colors.white70);
      case MessageStatus.delivered:
        return const Icon(Icons.done_all, size: 13, color: Colors.white70);
      case MessageStatus.read:
        return const Icon(Icons.done_all, size: 13, color: Color(0xFFB3E5FC));
      case MessageStatus.failed:
        return const Icon(Icons.error_outline, size: 13, color: Colors.redAccent);
    }
  }
}

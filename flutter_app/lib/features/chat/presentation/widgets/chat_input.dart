import 'dart:async';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

class ChatInput extends StatefulWidget {
  const ChatInput({
    super.key,
    required this.onSend,
    required this.onTypingChanged,
  });

  final ValueChanged<String> onSend;
  final ValueChanged<bool> onTypingChanged;

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _showEmoji = false;
  Timer? _typingTimer;
  bool _emitTypingTrue = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_handleTextChange);
  }

  void _handleTextChange() {
    final hasText = _controller.text.trim().isNotEmpty;
    if (hasText && !_emitTypingTrue) {
      _emitTypingTrue = true;
      widget.onTypingChanged(true);
    }
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(milliseconds: 1500), () {
      if (_emitTypingTrue) {
        _emitTypingTrue = false;
        widget.onTypingChanged(false);
      }
    });
    setState(() {}); // re-render send button
  }

  void _toggleEmoji() {
    if (_showEmoji) {
      _focus.requestFocus();
    } else {
      _focus.unfocus();
    }
    setState(() => _showEmoji = !_showEmoji);
  }

  void _send() {
    final txt = _controller.text.trim();
    if (txt.isEmpty) return;
    widget.onSend(txt);
    _controller.clear();
    if (_emitTypingTrue) {
      _emitTypingTrue = false;
      widget.onTypingChanged(false);
    }
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasText = _controller.text.trim().isNotEmpty;

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            color: AppColors.background,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IconButton(
                  icon: Icon(
                    _showEmoji ? Icons.keyboard_outlined : Icons.sentiment_satisfied_alt_outlined,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: _toggleEmoji,
                ),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focus,
                    minLines: 1,
                    maxLines: 5,
                    onTap: () {
                      if (_showEmoji) setState(() => _showEmoji = false);
                    },
                    style: const TextStyle(fontSize: 15),
                    decoration: const InputDecoration(
                      hintText: 'Message',
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Material(
                  color: hasText ? AppColors.accent : AppColors.textMuted.withOpacity(0.4),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: hasText ? _send : null,
                    child: const SizedBox(
                      width: 44, height: 44,
                      child: Icon(Icons.send_rounded, color: Colors.white, size: 20),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_showEmoji)
            SizedBox(
              height: 280,
              child: EmojiPicker(
                onEmojiSelected: (_, emoji) {
                  _controller.text = _controller.text + emoji.emoji;
                  _controller.selection = TextSelection.fromPosition(
                    TextPosition(offset: _controller.text.length),
                  );
                },
                config: const Config(
                  emojiViewConfig: EmojiViewConfig(columns: 8),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

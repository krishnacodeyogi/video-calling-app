import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.name, this.url, this.size = 44, this.online});

  final String name;
  final String? url;
  final double size;
  final bool? online;

  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty ? '?' : name.trim()[0].toUpperCase();
    final avatar = ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: (url != null && url!.isNotEmpty)
            ? Image.network(url!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _fallback(initial))
            : _fallback(initial),
      ),
    );

    if (online == null) return avatar;
    return Stack(children: [
      avatar,
      Positioned(
        right: 0,
        bottom: 0,
        child: Container(
          width: size * 0.28,
          height: size * 0.28,
          decoration: BoxDecoration(
            color: online! ? AppColors.online : AppColors.textMuted,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.surface, width: 2),
          ),
        ),
      ),
    ]);
  }

  Widget _fallback(String initial) => Container(
        color: AppColors.accent.withOpacity(0.12),
        alignment: Alignment.center,
        child: Text(
          initial,
          style: TextStyle(
            color: AppColors.accent,
            fontWeight: FontWeight.w700,
            fontSize: size * 0.4,
          ),
        ),
      );
}

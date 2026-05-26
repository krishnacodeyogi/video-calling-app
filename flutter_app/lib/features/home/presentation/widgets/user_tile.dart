import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/avatar.dart';
import '../../data/user_repository.dart';

class UserTile extends StatelessWidget {
  const UserTile({super.key, required this.user, required this.onTap, required this.onCall});

  final AppUser user;
  final VoidCallback onTap;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            UserAvatar(name: user.name, url: user.avatar, online: user.isOnline, size: 52),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    lastSeenLabel(user.lastSeen, isOnline: user.isOnline),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: user.isOnline ? AppColors.online : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Video call',
              icon: const Icon(Icons.videocam_outlined, color: AppColors.accent),
              onPressed: onCall,
            ),
          ],
        ),
      ),
    );
  }
}

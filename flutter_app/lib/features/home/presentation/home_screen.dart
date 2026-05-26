import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/avatar.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../call/presentation/call_provider.dart';
import 'home_provider.dart';
import 'widgets/user_tile.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<HomeProvider>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final home = context.watch<HomeProvider>();
    final auth = context.read<AuthProvider>();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            UserAvatar(name: auth.name ?? '?', url: auth.avatar, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(auth.name ?? '', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                  Text(
                    auth.email ?? '',
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary, fontWeight: FontWeight.w400),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => context.read<AuthProvider>().signOut(),
            icon: const Icon(Icons.logout_rounded, size: 22, color: AppColors.textSecondary),
            tooltip: 'Sign out',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => context.read<HomeProvider>().load(),
        child: _buildBody(home),
      ),
    );
  }

  Widget _buildBody(HomeProvider home) {
    if (home.loading && home.users.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: AppColors.accent));
    }
    if (home.error != null && home.users.isEmpty) {
      return _empty('Couldn’t load users.\n${home.error}', Icons.error_outline);
    }
    if (home.users.isEmpty) {
      return _empty('No other users yet.\nInvite someone to start a conversation.', Icons.people_outline);
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemBuilder: (_, i) {
        final u = home.users[i];
        return UserTile(
          user: u,
          onTap: () => Navigator.of(context).pushNamed('/chat', arguments: u),
          onCall: () => context.read<CallProvider>().startOutgoing(context, u),
        );
      },
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 80, endIndent: 16),
      itemCount: home.users.length,
    );
  }

  Widget _empty(String msg, IconData icon) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 120),
          Icon(icon, size: 56, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              msg,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 14, height: 1.4),
            ),
          ),
        ],
      );
}

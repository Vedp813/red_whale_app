import 'package:flutter/material.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';

import '../provider/auth_provider_signin.dart';
import '../screens/my_tasks_screen.dart';
import '../theme/app_theme.dart';
import 'tosty.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({
    super.key,
    required this.auth,
    required this.photo,
    required this.displayName,
  });

  final AuthProviderSignIn auth;
  final String? photo;
  final String displayName;

  String get _initial {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return 'R';
    return trimmed[0].toUpperCase();
  }

  void _showHowItWorksSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
          decoration: BoxDecoration(
            color: AppTheme.drawerBg,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Text(
                  'How Red Whale Works',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              SizedBox(height: 18),
              _GuideRow(
                icon: Icons.touch_app_rounded,
                color: AppTheme.whaleLight,
                title: '1. Hold to Dive In',
                subtitle:
                    'Press and hold the Red Whale as it swims toward you to reveal today\'s mindful challenge.',
              ),
              SizedBox(height: 14),
              _GuideRow(
                icon: Icons.wb_twilight_rounded,
                color: Colors.amber,
                title: '2. Complete Before Local Midnight',
                subtitle:
                    'Add an optional photo or reflection note and submit to earn +1 Fish Coin and grow your streak.',
              ),
              SizedBox(height: 14),
              _GuideRow(
                icon: Icons.auto_awesome_rounded,
                color: Color(0xFF4FC3F7),
                title: '3. One Fresh Wave Every Day',
                subtitle:
                    'A brand-new challenge unlocks automatically at 12:00 AM in your local timezone.',
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppTheme.cardWhite,
        title: const Text(
          'Delete Account?',
          style: TextStyle(
            color: AppTheme.oceanDeep,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: const Text(
          'This will permanently delete your Red Whale account, streaks, fish coins, and task submissions.',
          style: TextStyle(color: Colors.black87, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.whaleCrimson,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    Navigator.pop(context);
    try {
      await auth.deleteAccount();
    } catch (e) {
      if (context.mounted) {
        showTosty(
          context,
          'Could not delete account: $e',
          type: TostyType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = auth.email ?? '';
    final hasPhoto = photo != null && photo!.isNotEmpty;

    return Drawer(
      backgroundColor: AppTheme.drawerBg,
      surfaceTintColor: Colors.transparent,
      elevation: 16,
      width: MediaQuery.of(context).size.width * 0.78,
      child: ColoredBox(
        color: AppTheme.drawerBg,
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                decoration: const BoxDecoration(
                  color: AppTheme.drawerCard,
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(28),
                    bottomRight: Radius.circular(28),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppTheme.whaleCrimson,
                          width: 2.5,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 28,
                        backgroundColor: AppTheme.oceanMid,
                        backgroundImage: hasPhoto ? NetworkImage(photo!) : null,
                        child: !hasPhoto
                            ? Text(
                                _initial,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      displayName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        email,
                        style: const TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _MiniDrawerChip(
                          icon: MdiIcons.fish,
                          iconColor: Colors.amber,
                          label: '${auth.credits} Coins',
                        ),
                        const SizedBox(width: 8),
                        _MiniDrawerChip(
                          icon: MdiIcons.fire,
                          iconColor: AppTheme.whaleLight,
                          label: '${auth.maxStreak} Best',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    _DrawerNavItem(
                      icon: Icons.task_alt_rounded,
                      label: 'My Tasks',
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const MyTasksScreen(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    _DrawerNavItem(
                      icon: Icons.lightbulb_outline_rounded,
                      label: 'How It Works',
                      onTap: () {
                        Navigator.pop(context);
                        _showHowItWorksSheet(context);
                      },
                    ),
                  ],
                ),
              ),
              const Spacer(),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Divider(color: AppTheme.dividerColor, thickness: 0.8),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                child: _DrawerNavItem(
                  icon: Icons.logout_rounded,
                  label: 'Log out',
                  isDestructive: true,
                  onTap: () async {
                    Navigator.pop(context);
                    await auth.signOut();
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => _confirmDeleteAccount(context),
                      child: const Text(
                        'Delete account',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Text(
                        'Red Whale · v1.0',
                        style: TextStyle(
                          color: AppTheme.textMuted.withValues(alpha: 0.65),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniDrawerChip extends StatelessWidget {
  const _MiniDrawerChip({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: iconColor, size: 15),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _GuideRow extends StatelessWidget {
  const _GuideRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.16),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DrawerNavItem extends StatelessWidget {
  const _DrawerNavItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? AppTheme.whaleLight : Colors.white;
    final bgColor = isDestructive
        ? AppTheme.whaleCrimson.withValues(alpha: 0.12)
        : Colors.white.withValues(alpha: 0.06);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        splashColor: Colors.white10,
        highlightColor: Colors.white10,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDestructive
                      ? AppTheme.whaleCrimson.withValues(alpha: 0.20)
                      : Colors.white.withValues(alpha: 0.10),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 14),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              if (!isDestructive)
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppTheme.textMuted.withValues(alpha: 0.6),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

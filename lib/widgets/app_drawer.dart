import 'package:flutter/material.dart';

import '../provider/auth_provider_signin.dart';
import '../screens/my_tasks_screen.dart';
import '../screens/ocean_sanctuary_screen.dart';
import '../services/google_auth_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import 'app_toast.dart';
import 'email_auth_sheet.dart';
import 'google_button.dart';
import 'vector_whale_art.dart';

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
      isScrollControlled: true,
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
          child: const SingleChildScrollView(
            child: Column(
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
                      "Press and hold the Red Whale to reveal today's shared mindful quest.",
                ),
                SizedBox(height: 14),
                _GuideRow(
                  icon: Icons.water_drop_outlined,
                  color: Color(0xFF4FC3F7),
                  title: '2. Compassionate Gentle Wave Swap',
                  subtitle:
                      'Rainstorm or low energy? Use 1 free Gentle Wave swap per day to keep your streak inclusive.',
                ),
                SizedBox(height: 14),
                _GuideRow(
                  icon: Icons.wb_twilight_rounded,
                  color: Colors.amber,
                  title: '3. Earn Fish Coins & Grow Your Sanctuary',
                  subtitle:
                      'Complete before 12:00 AM local midnight to unlock Streak Buoy Shields, Ocean Themes & Reef Companions.',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showRemindersSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _RemindersSheet(
        completedToday: auth.curTaskStatus.toUpperCase() == 'DONE',
      ),
    );
  }

  void _showSaveGuestProgressSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
          decoration: BoxDecoration(
            color: AppTheme.drawerBg,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Save Your Streak Forever',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Connect Google or Email to back up your ${auth.streak}-day streak & ${auth.credits} Fish Coins across devices.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                GoogleButton(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await GoogleAuthService.signInWithGoogle(context);
                  },
                ),
                const SizedBox(height: 10),
                AccessibleAuthButton(
                  label: 'Continue with Email',
                  leadingIcon: const Icon(
                    Icons.mail_outline_rounded,
                    color: Colors.white,
                    size: 21,
                  ),
                  backgroundColor: AppTheme.drawerCard,
                  foregroundColor: Colors.white,
                  borderColor: Colors.white24,
                  onPressed: () {
                    Navigator.pop(ctx);
                    showEmailAuthSheet(context, initialRegisterMode: true);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final hostContext =
        Scaffold.maybeOf(context)?.context ?? Navigator.of(context).context;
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
          'This permanently deletes your Red Whale account, streaks, Fish Coins, and uploaded wave photos.',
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
      if (hostContext.mounted) {
        AppToast.show(
          hostContext,
          'Could not delete account: $e',
          type: AppToastType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = auth.isGuest ? 'Guest Session (Local)' : (auth.email ?? '');
    final hasPhoto = photo != null && photo!.isNotEmpty;

    return Drawer(
      backgroundColor: AppTheme.drawerBg,
      surfaceTintColor: Colors.transparent,
      elevation: 16,
      width: (MediaQuery.sizeOf(context).width * 0.78).clamp(260.0, 340.0),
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
                      padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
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
                              radius: 26,
                              backgroundColor: AppTheme.oceanMid,
                              backgroundImage: hasPhoto
                                  ? NetworkImage(photo!)
                                  : null,
                              child: !hasPhoto
                                  ? Text(
                                      _initial,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 21,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            displayName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 19,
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
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _MiniDrawerChip(
                                iconWidget: const FishCoinIcon(
                                  size: 14,
                                  color: Colors.amber,
                                ),
                                label: '${auth.credits} Coins',
                              ),
                              _MiniDrawerChip(
                                iconWidget: const Icon(
                                  Icons.local_fire_department_rounded,
                                  color: AppTheme.whaleLight,
                                  size: 15,
                                ),
                                label: '${auth.maxStreak} Best',
                              ),
                              if (auth.buoyShields > 0)
                                _MiniDrawerChip(
                                  iconWidget: const Icon(
                                    Icons.support_rounded,
                                    color: Color(0xFF4FC3F7),
                                    size: 15,
                                  ),
                                  label: '${auth.buoyShields} Buoy',
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Navigation items (strictly NO "Ocean Home" per user preference!)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          if (auth.isGuest) ...[
                            _DrawerNavItem(
                              icon: Icons.cloud_upload_outlined,
                              label: 'Save Streak Forever',
                              highlightAccent: true,
                              onTap: () {
                                final hostContext =
                                    Scaffold.maybeOf(context)?.context ??
                                    Navigator.of(context).context;
                                Navigator.pop(context);
                                _showSaveGuestProgressSheet(hostContext);
                              },
                            ),
                            const SizedBox(height: 10),
                          ],
                          _DrawerNavItem(
                            icon: Icons.water_rounded,
                            label: 'Ocean Sanctuary',
                            onTap: () {
                              final nav = Navigator.of(context);
                              nav.pop();
                              nav.push(
                                MaterialPageRoute(
                                  builder: (_) => const OceanSanctuaryScreen(),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          _DrawerNavItem(
                            icon: Icons.task_alt_rounded,
                            label: 'My Tasks',
                            onTap: () {
                              final nav = Navigator.of(context);
                              nav.pop();
                              nav.push(
                                MaterialPageRoute(
                                  builder: (_) => const MyTasksScreen(),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          _DrawerNavItem(
                            icon: Icons.notifications_none_rounded,
                            label: 'Wave Reminders',
                            onTap: () {
                              final hostContext =
                                  Scaffold.maybeOf(context)?.context ??
                                  Navigator.of(context).context;
                              Navigator.pop(context);
                              _showRemindersSheet(hostContext);
                            },
                          ),
                          const SizedBox(height: 10),
                          _DrawerNavItem(
                            icon: Icons.lightbulb_outline_rounded,
                            label: 'How It Works',
                            onTap: () {
                              final hostContext =
                                  Scaffold.maybeOf(context)?.context ??
                                  Navigator.of(context).context;
                              Navigator.pop(context);
                              _showHowItWorksSheet(hostContext);
                            },
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24),
                      child: Divider(
                        color: AppTheme.dividerColor,
                        thickness: 0.8,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                      child: _DrawerNavItem(
                        icon: Icons.logout_rounded,
                        label: auth.isGuest ? 'Exit Guest Mode' : 'Log out',
                        isDestructive: true,
                        onTap: () async {
                          Navigator.pop(context);
                          await auth.signOut();
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            if (!auth.isGuest)
                              TextButton(
                                onPressed: () =>
                                    _confirmDeleteAccount(context),
                                child: const Text(
                                  'Delete account',
                                  style: TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              )
                            else
                              const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: Text(
                                'Red Whale · v2.0',
                                style: TextStyle(
                                  color: AppTheme.textMuted.withValues(
                                    alpha: 0.72,
                                  ),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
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

class _RemindersSheet extends StatefulWidget {
  final bool completedToday;
  const _RemindersSheet({required this.completedToday});

  @override
  State<_RemindersSheet> createState() => _RemindersSheetState();
}

class _RemindersSheetState extends State<_RemindersSheet> {
  bool _morning = false;
  bool _evening = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final (m, e) = await NotificationService.loadPreferences();
    if (!mounted) return;
    setState(() {
      _morning = m;
      _evening = e;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
      decoration: BoxDecoration(
        color: AppTheme.drawerBg,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Gentle Wave Reminders',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Evening Streak Rescue automatically silences itself as soon as you complete today\'s wave.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          if (!_loaded)
            const Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(color: Colors.white),
            )
          else ...[
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: AppTheme.whaleLight,
              title: const Text(
                'Morning Wave (9:00 AM)',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: const Text(
                'A quiet nudge when your daily quest awaits.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12.5),
              ),
              value: _morning,
              onChanged: (val) async {
                setState(() => _morning = val);
                await NotificationService.setMorningWaveEnabled(val);
              },
            ),
            const Divider(color: AppTheme.dividerColor),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              activeThumbColor: AppTheme.whaleLight,
              title: const Text(
                'Evening Streak Rescue (8:30 PM)',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: const Text(
                'Only alerts you if today\'s wave is still unfinished.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 12.5),
              ),
              value: _evening,
              onChanged: (val) async {
                setState(() => _evening = val);
                await NotificationService.setEveningStreakRescueEnabled(
                  val,
                  completedToday: widget.completedToday,
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniDrawerChip extends StatelessWidget {
  const _MiniDrawerChip({required this.iconWidget, required this.label});

  final Widget iconWidget;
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
          iconWidget,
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
    this.highlightAccent = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;
  final bool highlightAccent;

  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? AppTheme.whaleLight : Colors.white;
    final bgColor = highlightAccent
        ? AppTheme.whaleCrimson.withValues(alpha: 0.28)
        : (isDestructive
              ? AppTheme.whaleCrimson.withValues(alpha: 0.12)
              : Colors.white.withValues(alpha: 0.06));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        splashColor: Colors.white10,
        highlightColor: Colors.white10,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(14),
            border: highlightAccent
                ? Border.all(color: AppTheme.whaleLight.withValues(alpha: 0.5))
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDestructive
                      ? AppTheme.whaleCrimson.withValues(alpha: 0.20)
                      : Colors.white.withValues(alpha: 0.10),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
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

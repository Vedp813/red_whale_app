import 'package:flutter/material.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';

import '../theme/app_theme.dart';

class Header extends StatelessWidget implements PreferredSizeWidget {
  const Header({
    super.key,
    required this.photoUrl,
    this.displayName,
    required this.title,
    required this.coins,
    required this.streak,
    required this.maxStreak,
    required this.onMenu,
  });

  final String? photoUrl;
  final String? displayName;
  final String title;
  final int coins;
  final int streak;
  final int maxStreak;
  final VoidCallback onMenu;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  String get _initial {
    final trimmed = (displayName ?? '').trim();
    if (trimmed.isEmpty) return 'R';
    return trimmed[0].toUpperCase();
  }

  void _showProgressSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 26),
          decoration: BoxDecoration(
            color: AppTheme.drawerBg,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Your Ocean Progress',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Complete one mindful challenge each day before local midnight to grow your streak and collect Fish Coins.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _StatSheetCard(
                      icon: MdiIcons.fish,
                      iconColor: Colors.amber,
                      value: '$coins',
                      label: 'Fish Coins',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatSheetCard(
                      icon: MdiIcons.fire,
                      iconColor: AppTheme.whaleLight,
                      value: '$streak',
                      label: 'Current Streak',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatSheetCard(
                      icon: Icons.emoji_events_rounded,
                      iconColor: const Color(0xFF4FC3F7),
                      value: '$maxStreak',
                      label: 'Best Streak',
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photoUrl != null && photoUrl!.isNotEmpty;

    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      leadingWidth: 60,
      leading: Padding(
        padding: const EdgeInsets.only(left: 14),
        child: Center(
          child: InkWell(
            onTap: onMenu,
            customBorder: const CircleBorder(),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppTheme.whaleLight.withValues(alpha: 0.85),
                  width: 2,
                ),
              ),
              child: CircleAvatar(
                radius: 17,
                backgroundColor: AppTheme.drawerCard,
                backgroundImage: hasPhoto ? NetworkImage(photoUrl!) : null,
                child: !hasPhoto
                    ? Text(
                        _initial,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 19,
          letterSpacing: 0.2,
        ),
      ),
      centerTitle: true,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: Center(
            child: Material(
              color: Colors.white.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(22),
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => _showProgressSheet(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        MdiIcons.fish,
                        color: Colors.amber,
                        size: 17,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '$coins',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 13,
                        margin: const EdgeInsets.symmetric(horizontal: 9),
                        color: Colors.white24,
                      ),
                      const Icon(
                        MdiIcons.fire,
                        color: AppTheme.whaleLight,
                        size: 17,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$streak',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatSheetCard extends StatelessWidget {
  const _StatSheetCard({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: AppTheme.drawerCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Column(
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

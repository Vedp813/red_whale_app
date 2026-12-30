import 'package:flutter/material.dart';

import '../screens/ocean_sanctuary_screen.dart';
import '../theme/app_theme.dart';
import 'vector_whale_art.dart';

class Header extends StatelessWidget implements PreferredSizeWidget {
  const Header({
    super.key,
    required this.photoUrl,
    this.displayName,
    required this.title,
    required this.coins,
    required this.streak,
    required this.maxStreak,
    this.buoyShields = 0,
    required this.onMenu,
  });

  final String? photoUrl;
  final String? displayName;
  final String title;
  final int coins;
  final int streak;
  final int maxStreak;
  final int buoyShields;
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
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.80,
          ),
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
          decoration: BoxDecoration(
            color: AppTheme.drawerBg,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: SingleChildScrollView(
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
                const SizedBox(height: 16),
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
                  'Complete one mindful real-world wave before local midnight to grow your streak and collect Fish Coins.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _StatSheetCard(
                        iconWidget: const FishCoinIcon(
                          size: 21,
                          color: Colors.amber,
                        ),
                        value: '$coins',
                        label: 'Fish Coins',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatSheetCard(
                        iconWidget: const Icon(
                          Icons.local_fire_department_rounded,
                          color: AppTheme.whaleLight,
                          size: 22,
                        ),
                        value: '$streak',
                        label: 'Day Streak',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatSheetCard(
                        iconWidget: const Icon(
                          Icons.support_rounded,
                          color: Color(0xFF4FC3F7),
                          size: 22,
                        ),
                        value: '$buoyShields/2',
                        label: 'Streak Buoys',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 50,
                    minWidth: double.infinity,
                  ),
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.whaleCrimson,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () {
                      final nav = Navigator.of(context);
                      Navigator.pop(ctx);
                      nav.push(
                        MaterialPageRoute(
                          builder: (_) => const OceanSanctuaryScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.water_rounded, size: 19),
                    label: const Text(
                      'Visit Fish Coin Ocean Sanctuary',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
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
          child: Semantics(
            button: true,
            label: 'Open navigation drawer',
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
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 18.5,
          letterSpacing: 0.2,
        ),
      ),
      centerTitle: true,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.50,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Material(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () => _showProgressSheet(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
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
                          const FishCoinIcon(size: 16, color: Colors.amber),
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
                            margin: const EdgeInsets.symmetric(horizontal: 8),
                            color: Colors.white24,
                          ),
                          const Icon(
                            Icons.local_fire_department_rounded,
                            color: AppTheme.whaleLight,
                            size: 17,
                          ),
                          const SizedBox(width: 3),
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
          ),
        ),
      ],
    );
  }
}

class _StatSheetCard extends StatelessWidget {
  const _StatSheetCard({
    required this.iconWidget,
    required this.value,
    required this.label,
  });

  final Widget iconWidget;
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
          iconWidget,
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.textMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

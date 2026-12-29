import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../provider/auth_provider_signin.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../theme/ocean_themes.dart';
import '../widgets/app_toast.dart';
import '../widgets/vector_whale_art.dart';

class OceanSanctuaryScreen extends StatefulWidget {
  const OceanSanctuaryScreen({super.key});

  @override
  State<OceanSanctuaryScreen> createState() => _OceanSanctuaryScreenState();
}

class _OceanSanctuaryScreenState extends State<OceanSanctuaryScreen> {
  String? _busyItemKey;

  static const List<({String id, String name, String desc, int cost})>
  _companions = [
    (
      id: 'sea_turtle',
      name: 'Friendly Sea Turtle',
      desc: 'Glides calmly beside your Red Whale on Home.',
      cost: 15,
    ),
    (
      id: 'manta_ray',
      name: 'Gentle Manta Ray',
      desc: 'Sweeps peacefully across your ocean currents.',
      cost: 15,
    ),
    (
      id: 'sea_otter',
      name: 'Playful Sea Otter',
      desc: 'Floats on its back cheering on your daily streak.',
      cost: 15,
    ),
  ];

  Future<void> _handleUnlock({
    required String itemType,
    required String itemId,
    required String displayLabel,
    required int cost,
  }) async {
    if (_busyItemKey != null) return;
    HapticFeedback.lightImpact();
    setState(() => _busyItemKey = '$itemType:$itemId');
    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);

    try {
      await auth.unlockSanctuaryItem(
        itemType: itemType,
        itemId: itemId,
        cost: cost,
      );
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      AppToast.show(
        context,
        'Unlocked $displayLabel!',
        type: AppToastType.success,
      );
    } on ApiException catch (e) {
      if (mounted) {
        AppToast.show(context, e.userMessage, type: AppToastType.info);
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(
          context,
          'Could not unlock item: $e',
          type: AppToastType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyItemKey = null);
      }
    }
  }

  Future<void> _handleEquip({
    required String itemType,
    String? itemId,
    required String displayLabel,
  }) async {
    if (_busyItemKey != null) return;
    HapticFeedback.selectionClick();
    setState(() => _busyItemKey = 'equip:$itemType:${itemId ?? "none"}');
    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);

    try {
      await auth.equipSanctuaryItem(itemType: itemType, itemId: itemId);
      if (mounted) {
        AppToast.show(
          context,
          '$displayLabel active!',
          type: AppToastType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(
          context,
          'Could not equip item: $e',
          type: AppToastType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyItemKey = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProviderSignIn>(context);
    final palette = OceanThemes.byId(auth.activeTheme);

    return Scaffold(
      backgroundColor: palette.bottomColor,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'Ocean Sanctuary',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const FishCoinIcon(size: 16, color: Colors.amber),
                    const SizedBox(width: 6),
                    Text(
                      '${auth.credits} Coins',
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
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.backgroundGradient()),
        child: SafeArea(
          child: Scrollbar(
            thumbVisibility: true,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
              children: [
                // Live Sanctuary Habitat Preview
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 96,
                        height: 82,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            const RedWhaleVectorIllustration(size: 76),
                            if (auth.activeCompanion != null)
                              Positioned(
                                right: -4,
                                bottom: -2,
                                child: ReefCompanionVector(
                                  companionId: auth.activeCompanion!,
                                  size: 36,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              palette.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '🛟 ${auth.buoyShields}/2 Streak Buoy Shields active',
                              style: const TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
                const _SectionHeader(
                  title: 'STREAK PROTECTION',
                  subtitle:
                      'Life happens — shields rescue a missed midnight deadline automatically.',
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: palette.cardSurface.withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppTheme.whaleCrimson.withValues(
                                alpha: 0.22,
                              ),
                            ),
                            child: const Icon(
                              Icons.support_rounded,
                              color: AppTheme.whaleLight,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Streak Buoy Shield',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'Active Buoys: ${auth.buoyShields} / 2 max',
                                  style: const TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: 48,
                          minWidth: double.infinity,
                        ),
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: auth.buoyShields >= 2
                                ? Colors.white12
                                : AppTheme.whaleCrimson,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed:
                              auth.buoyShields >= 2 || _busyItemKey != null
                              ? null
                              : () => _handleUnlock(
                                  itemType: 'buoy_shield',
                                  itemId: 'streak_buoy',
                                  displayLabel: 'Streak Buoy Shield',
                                  cost: 5,
                                ),
                          child: Text(
                            auth.buoyShields >= 2
                                ? 'Max 2 Buoys Active'
                                : 'Add Streak Buoy Shield · 5 Fish Coins',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 26),
                const _SectionHeader(
                  title: 'OCEAN DEPTH THEMES',
                  subtitle: 'Transform the waters around your daily ritual.',
                ),
                const SizedBox(height: 10),
                ...OceanThemes.catalog.map((themeItem) {
                  final unlocked = auth.unlockedThemes.contains(themeItem.id);
                  final equipped = auth.activeTheme == themeItem.id;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: palette.cardSurface.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: equipped
                              ? themeItem.accentColor
                              : Colors.white.withValues(alpha: 0.12),
                          width: equipped ? 1.8 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: themeItem.backgroundGradient(),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.35),
                                width: 1.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  themeItem.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  themeItem.subtitle,
                                  style: const TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 42),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: equipped
                                    ? const Color(0xFF27AE60)
                                    : (unlocked
                                          ? Colors.white.withValues(alpha: 0.16)
                                          : AppTheme.whaleCrimson),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: equipped || _busyItemKey != null
                                  ? null
                                  : () {
                                      if (unlocked) {
                                        _handleEquip(
                                          itemType: 'theme',
                                          itemId: themeItem.id,
                                          displayLabel: themeItem.name,
                                        );
                                      } else {
                                        _handleUnlock(
                                          itemType: 'theme',
                                          itemId: themeItem.id,
                                          displayLabel: themeItem.name,
                                          cost: themeItem.cost,
                                        );
                                      }
                                    },
                              child: Text(
                                equipped
                                    ? 'Active'
                                    : (unlocked
                                          ? 'Equip'
                                          : '${themeItem.cost} Coins'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),

                const SizedBox(height: 20),
                const _SectionHeader(
                  title: 'REEF COMPANIONS',
                  subtitle:
                      'Invite a peaceful ocean friend to swim beside the Red Whale.',
                ),
                const SizedBox(height: 10),
                ..._companions.map((comp) {
                  final unlocked = auth.unlockedCompanions.contains(comp.id);
                  final equipped = auth.activeCompanion == comp.id;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: palette.cardSurface.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: equipped
                              ? palette.accentColor
                              : Colors.white.withValues(alpha: 0.12),
                          width: equipped ? 1.8 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.black.withValues(alpha: 0.18),
                            ),
                            child: ReefCompanionVector(
                              companionId: comp.id,
                              size: 38,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  comp.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  comp.desc,
                                  style: const TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 42),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: equipped
                                    ? const Color(0xFF27AE60)
                                    : (unlocked
                                          ? Colors.white.withValues(alpha: 0.16)
                                          : AppTheme.whaleCrimson),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: _busyItemKey != null
                                  ? null
                                  : () {
                                      if (equipped) {
                                        _handleEquip(
                                          itemType: 'companion',
                                          itemId: 'none',
                                          displayLabel: 'Solo Whale',
                                        );
                                      } else if (unlocked) {
                                        _handleEquip(
                                          itemType: 'companion',
                                          itemId: comp.id,
                                          displayLabel: comp.name,
                                        );
                                      } else {
                                        _handleUnlock(
                                          itemType: 'companion',
                                          itemId: comp.id,
                                          displayLabel: comp.name,
                                          cost: comp.cost,
                                        );
                                      }
                                    },
                              child: Text(
                                equipped
                                    ? 'Resting'
                                    : (unlocked
                                          ? 'Invite'
                                          : '${comp.cost} Coins'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionHeader({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: const TextStyle(color: AppTheme.textMuted, fontSize: 12.5),
        ),
      ],
    );
  }
}

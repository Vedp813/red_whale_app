import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../provider/auth_provider_signin.dart';
import '../services/google_auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/email_auth_sheet.dart';
import '../widgets/google_button.dart';
import '../widgets/vector_whale_art.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _googleLoading = false;

  Future<void> _onDiveAsGuest() async {
    if (_googleLoading) return;
    HapticFeedback.mediumImpact();
    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
    await auth.enterGuestMode();
  }

  Future<void> _onGoogle() async {
    if (_googleLoading) return;
    setState(() => _googleLoading = true);
    final success = await GoogleAuthService.signInWithGoogle(context);
    if (!mounted) return;
    setState(() => _googleLoading = false);
    if (success) {
      AppToast.show(
        context,
        'Welcome to Red Whale!',
        type: AppToastType.success,
      );
    }
  }

  Future<void> _onEmail() async {
    if (_googleLoading) return;
    await showEmailAuthSheet(context);
  }

  void _showFeaturePreviewSheet({
    required IconData icon,
    required Color accent,
    required String title,
    required String headline,
    required String description,
  }) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.76,
          ),
          margin: const EdgeInsets.fromLTRB(12, 36, 12, 16),
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
          decoration: BoxDecoration(
            color: AppTheme.drawerBg,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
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
                const SizedBox(height: 18),
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.18),
                  ),
                  child: Icon(icon, color: accent, size: 28),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  headline,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: accent,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 48,
                    minWidth: double.infinity,
                  ),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.whaleCrimson,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _onDiveAsGuest();
                    },
                    child: const Text(
                      'Try It Right Now — No Account Needed',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text(
                    'Close',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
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

  void _showLegalDocumentSheet({required String title, required String body}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
          ),
          margin: const EdgeInsets.fromLTRB(12, 24, 12, 16),
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
          decoration: BoxDecoration(
            color: AppTheme.drawerBg,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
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
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: Scrollbar(
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    child: Text(
                      body,
                      style: const TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 13.5,
                        height: 1.55,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'Close',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeroSection({required bool compact}) {
    final avatarSize = compact ? 104.0 : 138.0;
    final whaleSize = compact ? 76.0 : 102.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        WhaleAnimationCoordinator(
          child: Container(
            width: avatarSize,
            height: avatarSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.08),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.16),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.whaleCrimson.withValues(alpha: 0.25),
                  blurRadius: 32,
                  spreadRadius: 3,
                ),
              ],
            ),
            child: RedWhaleVectorIllustration(
              size: whaleSize,
              showWaterSpout: true,
            ),
          ),
        ),
        SizedBox(height: compact ? 12 : 18),
        Text(
          'Red Whale',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: compact ? 26 : 31,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'One mindful real-world quest every day,\nunlocked on your local time.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppTheme.textMuted,
            fontSize: 14,
            height: 1.4,
          ),
        ),
        SizedBox(height: compact ? 12 : 18),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            _InteractiveFeaturePill(
              iconWidget: const Icon(
                Icons.touch_app_rounded,
                size: 15,
                color: AppTheme.whaleLight,
              ),
              label: 'Hold to Dive',
              onTap: () => _showFeaturePreviewSheet(
                icon: Icons.touch_app_rounded,
                accent: AppTheme.whaleLight,
                title: 'Hold to Dive In',
                headline: 'Tactile 1.4-second bioluminescent reveal',
                description:
                    'Press and hold the peaceful Red Whale each day to feel concentric ocean ripples and reveal one gentle real-world quest.',
              ),
            ),
            _InteractiveFeaturePill(
              iconWidget: const Icon(
                Icons.local_fire_department_rounded,
                size: 15,
                color: Color(0xFFFF7043),
              ),
              label: 'Daily Streaks',
              onTap: () => _showFeaturePreviewSheet(
                icon: Icons.local_fire_department_rounded,
                accent: const Color(0xFFFF7043),
                title: 'Compassionate Daily Streaks',
                headline: 'Weather-proof Gentle Waves & Streak Buoy Shields',
                description:
                    'Swap outdoor quests 1-tap during rain or low energy, and protect your streak with Streak Buoy Shields when life happens.',
              ),
            ),
            _InteractiveFeaturePill(
              iconWidget: const FishCoinIcon(size: 15, color: Colors.amber),
              label: 'Fish Coins',
              onTap: () => _showFeaturePreviewSheet(
                icon: Icons.water_rounded,
                accent: Colors.amber,
                title: 'Fish Coin Ocean Sanctuary',
                headline: 'Earn +1 Fish Coin for every completed wave',
                description:
                    'Spend earned Fish Coins to invite Sea Turtles, Manta Rays, or Otters and unlock Bioluminescent & Aurora ocean themes.',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAuthCard() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(18.0),
          decoration: BoxDecoration(
            color: AppTheme.cardWhite,
            borderRadius: BorderRadius.circular(24.0),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Primary Guest-First CTA: zero account wall before first magic!
              Semantics(
                button: true,
                label: 'Dive In Now — No Account Needed',
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 54,
                    minWidth: double.infinity,
                  ),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.whaleCrimson,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _googleLoading ? null : _onDiveAsGuest,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.waves_rounded, size: 20),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Dive In Now — No Account Needed',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15.5,
                              height: 1.25,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              GoogleButton(
                isLoading: _googleLoading,
                onPressed: _googleLoading ? null : _onGoogle,
              ),
              const SizedBox(height: 10),
              AccessibleAuthButton(
                label: 'Continue with Email',
                leadingIcon: const Icon(
                  Icons.mail_outline_rounded,
                  color: AppTheme.oceanDeep,
                  size: 21,
                ),
                borderColor: Colors.black26,
                foregroundColor: const Color(0xFF0C354A),
                onPressed: _googleLoading ? null : _onEmail,
              ),
              const SizedBox(height: 10),
              const Text(
                'Try today\'s quest first — save your streak to an account anytime.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.black54,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: AppTheme.textMuted,
              ),
              onPressed: () => _showLegalDocumentSheet(
                title: 'Privacy Policy',
                body:
                    'Red Whale Privacy Promise (v2.0)\n\n'
                    '1. Zero GPS Tracking: Every optional quest photo has EXIF GPS location coordinates and camera serial metadata stripped automatically on your device before upload.\n\n'
                    '2. No Toxic Social Graph: Global Wave reflections are 100% anonymous — no usernames, follower counts, or public profiles are ever displayed.\n\n'
                    '3. Local-First Guest Mode: Guest progress stays strictly on your device until you choose to sync an account.\n\n'
                    '4. Instant Account Deletion: Selecting "Delete account" in the drawer permanently purges your profile, task history, and stored media.',
              ),
              child: const Text(
                'Privacy Policy',
                style: TextStyle(
                  fontSize: 12,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            const Text(
              '·',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
            ),
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: AppTheme.textMuted,
              ),
              onPressed: () => _showLegalDocumentSheet(
                title: 'Terms of Service',
                body:
                    'Red Whale Terms of Mindful Use (v2.0)\n\n'
                    '1. Mindful Safety First: Always prioritize your personal safety, weather conditions, and physical wellbeing. Use the free daily "Gentle Wave Swap" whenever outdoors or physical quests are unsuitable.\n\n'
                    '2. Respectful Anonymous Reflections: Reflections shared to the Global Wave Pulse must contain no personal contact details, links, or harmful language.\n\n'
                    '3. Fair Play: Daily streaks and Fish Coins unlock once per real local calendar day.',
              ),
              child: const Text(
                'Terms of Service',
                style: TextStyle(
                  fontSize: 12,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF062637),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF125E82),
              AppTheme.oceanDeep,
              Color(0xFF062637),
            ],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Adaptive 2-column layout only when viewport is genuinely wide enough (>= 600dp)
              final bool useTwoColumn =
                  constraints.maxWidth >= 600 &&
                  (constraints.maxWidth > constraints.maxHeight ||
                      constraints.maxWidth >= 680);
              final bool isShortSplitScreen =
                  !useTwoColumn && constraints.maxHeight < 620;

              if (useTwoColumn) {
                return Scrollbar(
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 14,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - 28).clamp(
                          0.0,
                          double.infinity,
                        ),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 920),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                flex: 5,
                                child: _buildHeroSection(compact: true),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                flex: 6,
                                child: _buildAuthCard(),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }

              return Scrollbar(
                thumbVisibility: true,
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    vertical: isShortSplitScreen ? 10.0 : 22.0,
                    horizontal: 20.0,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 430),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildHeroSection(compact: isShortSplitScreen),
                          SizedBox(height: isShortSplitScreen ? 14 : 24),
                          _buildAuthCard(),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _InteractiveFeaturePill extends StatelessWidget {
  const _InteractiveFeaturePill({
    required this.iconWidget,
    required this.label,
    required this.onTap,
  });

  final Widget iconWidget;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Preview $label',
      child: Material(
        color: Colors.white.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                iconWidget,
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

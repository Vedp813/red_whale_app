import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/task_model.dart';
import '../provider/auth_provider_signin.dart';
import '../theme/app_theme.dart';
import '../theme/ocean_themes.dart';
import '../widgets/app_drawer.dart';
import '../widgets/app_toast.dart';
import '../widgets/header.dart';
import '../widgets/vector_whale_art.dart';
import 'task_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // 1.4-second bioluminescent water-ripple "Hold to Dive" controller (0 FPS when idle!)
  late final AnimationController _chargeCtrl;

  // Full-screen dive transition controller (0 FPS when idle!)
  late final AnimationController _surgeCtrl;

  int? _activePointerId;
  int _lastHapticMilestone = 0;
  bool _isSurgingToPage = false;
  bool _isDrawerOpen = false;
  bool _reduceMotion = false;

  Timer? _midnightTimer;
  Duration _untilMidnight = Duration.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _computeTimeUntilLocalMidnight();

    // Lightweight 60-second clock check (zero per-frame repaints!)
    _midnightTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (mounted) {
        _computeTimeUntilLocalMidnight();
        setState(() {});
      }
    });

    _chargeCtrl =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 1400),
            reverseDuration: const Duration(milliseconds: 380),
          )
          ..addListener(_onChargeTick)
          ..addStatusListener(_onChargeStatus);

    _surgeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      if (_chargeCtrl.isAnimating) _chargeCtrl.stop();
      if (_surgeCtrl.isAnimating) _surgeCtrl.stop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _computeTimeUntilLocalMidnight();
      final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
      unawaited(auth.flushOfflineQueue());
      unawaited(auth.prefetchTodayQuest());
    } else {
      _activePointerId = null;
      if (_chargeCtrl.isAnimating) _chargeCtrl.stop();
      if (_surgeCtrl.isAnimating) _surgeCtrl.stop();
    }
  }

  void _computeTimeUntilLocalMidnight() {
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    final diff = nextMidnight.difference(now);
    _untilMidnight = diff.isNegative ? Duration.zero : diff;
  }

  String get _formattedMidnightCountdown {
    final h = _untilMidnight.inHours;
    final m = _untilMidnight.inMinutes.remainder(60);
    if (h <= 0) return '${m}m';
    return '${h}h ${m}m';
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnightTimer?.cancel();
    _chargeCtrl.dispose();
    _surgeCtrl.dispose();
    super.dispose();
  }

  void _onChargeTick() {
    if (_chargeCtrl.status != AnimationStatus.forward) return;
    final v = _chargeCtrl.value;
    // Accelerating heartbeat haptic pulse over 1.4 seconds
    if (v >= 0.85 && _lastHapticMilestone < 4) {
      _lastHapticMilestone = 4;
      HapticFeedback.mediumImpact();
    } else if (v >= 0.62 && _lastHapticMilestone < 3) {
      _lastHapticMilestone = 3;
      HapticFeedback.lightImpact();
    } else if (v >= 0.38 && _lastHapticMilestone < 2) {
      _lastHapticMilestone = 2;
      HapticFeedback.selectionClick();
    } else if (v >= 0.16 && _lastHapticMilestone < 1) {
      _lastHapticMilestone = 1;
      HapticFeedback.selectionClick();
    }
  }

  void _onChargeStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed &&
        !_isSurgingToPage &&
        !_isDrawerOpen) {
      unawaited(_completeHoldAndDive());
    }
  }

  void _onWhalePointerDown(PointerDownEvent event, bool isCompletedToday) {
    if (_isDrawerOpen || _isSurgingToPage) return;
    if (_activePointerId != null) return;

    if (isCompletedToday) {
      // Sleeping whale easter egg: gentle chirp toast without burning continuous frames!
      HapticFeedback.selectionClick();
      AppToast.show(
        context,
        'Whale chirps softly… resting until 12:00 AM ($_formattedMidnightCountdown left).',
        type: AppToastType.info,
        duration: const Duration(seconds: 2),
      );
      return;
    }

    if (_reduceMotion) {
      unawaited(_triggerInstantAccessibleDive());
      return;
    }

    _activePointerId = event.pointer;
    _lastHapticMilestone = 0;
    HapticFeedback.selectionClick();

    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
    unawaited(auth.prefetchTodayQuest());
    _chargeCtrl.forward();
  }

  void _onWhalePointerUpOrCancel(int pointerId, bool isCompletedToday) {
    if (_activePointerId != pointerId) return;
    _activePointerId = null;

    if (isCompletedToday ||
        _isSurgingToPage ||
        _chargeCtrl.status == AnimationStatus.completed) {
      return;
    }

    final bool wasShortTap = _chargeCtrl.value < (260.0 / 1400.0);
    _chargeCtrl.reverse();

    if (wasShortTap && !_isDrawerOpen && mounted) {
      AppToast.show(
        context,
        'Press & hold the Red Whale for 1.4s to dive into today\'s quest!',
        type: AppToastType.info,
      );
    }
  }

  Future<void> _triggerInstantAccessibleDive() async {
    if (_isSurgingToPage || _isDrawerOpen) return;
    HapticFeedback.mediumImpact();
    await _navigateToDailyTask(skipSurgeAnimation: true);
  }

  Future<void> _completeHoldAndDive() async {
    if (_isSurgingToPage || _isDrawerOpen) return;
    HapticFeedback.heavyImpact();
    await _navigateToDailyTask(skipSurgeAnimation: _reduceMotion);
  }

  Future<void> _navigateToDailyTask({required bool skipSurgeAnimation}) async {
    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
    final TaskModel quest = auth.todayQuest;
    final bool alreadyDone = auth.curTaskStatus.toUpperCase() == 'DONE';

    setState(() => _isSurgingToPage = true);
    if (!skipSurgeAnimation) {
      await _surgeCtrl.forward(from: 0);
    }
    if (!mounted) return;

    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: skipSurgeAnimation
            ? Duration.zero
            : const Duration(milliseconds: 320),
        reverseTransitionDuration: skipSurgeAnimation
            ? Duration.zero
            : const Duration(milliseconds: 260),
        pageBuilder: (context, animation, secondaryAnimation) {
          return DailyTaskScreen(
            task: quest,
            token: auth.idToken ?? '',
            alreadyCompletedToday: alreadyDone,
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (skipSurgeAnimation) return child;
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(opacity: curved, child: child);
        },
      ),
    );

    if (!mounted) return;
    _activePointerId = null;
    _surgeCtrl.reset();
    _chargeCtrl.reset();
    _computeTimeUntilLocalMidnight();
    setState(() => _isSurgingToPage = false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProviderSignIn>(context);
    final rawName = (auth.displayName ?? '').trim();
    final displayName = rawName.isNotEmpty ? rawName : 'Explorer';
    final firstName = displayName.split(' ').first;
    final isCompletedToday = auth.curTaskStatus.toUpperCase() == 'DONE';
    final palette = OceanThemes.byId(auth.activeTheme);
    final showAccessibleOneTap =
        _reduceMotion || MediaQuery.accessibleNavigationOf(context);

    // Root Scaffold preserves solid AppDrawer & modal scrim z-order strictly above the whale stage!
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: palette.bottomColor,
      extendBodyBehindAppBar: true,
      drawerScrimColor: Colors.black.withValues(alpha: 0.64),
      onDrawerChanged: (isOpened) {
        setState(() => _isDrawerOpen = isOpened);
        if (isOpened) {
          _activePointerId = null;
          _chargeCtrl.reset();
        }
      },
      drawer: AppDrawer(
        auth: auth,
        photo: auth.photoUrl,
        displayName: displayName,
      ),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: AnimatedBuilder(
          animation: Listenable.merge([_chargeCtrl, _surgeCtrl]),
          builder: (context, child) {
            final charge = Curves.easeInOutCubic.transform(_chargeCtrl.value);
            final surge = Curves.easeInExpo.transform(_surgeCtrl.value);
            final opacity =
                (1.0 - (charge * 0.68) - (surge * 0.32)).clamp(0.0, 1.0);
            return IgnorePointer(
              ignoring: _isSurgingToPage || _chargeCtrl.value > 0.25,
              child: Opacity(opacity: opacity, child: child),
            );
          },
          child: Header(
            photoUrl: auth.photoUrl,
            displayName: displayName,
            title: 'Red Whale',
            streak: auth.streak,
            maxStreak: auth.maxStreak,
            coins: auth.credits,
            buoyShields: auth.buoyShields,
            onMenu: () => _scaffoldKey.currentState?.openDrawer(),
          ),
        ),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: palette.backgroundGradient(
            isNightCompleted: isCompletedToday,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (isCompletedToday)
              const Positioned(
                top: 86,
                right: 28,
                child: IgnorePointer(
                  child: Icon(
                    Icons.nights_stay_rounded,
                    size: 38,
                    color: Color(0x55FFF9C4),
                  ),
                ),
              ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final bool isCompactLandscape =
                      constraints.maxWidth >= 560 &&
                      constraints.maxWidth > constraints.maxHeight;
                  final bool isShortHeight = constraints.maxHeight < 540;
                  final double stageSize =
                      (isCompactLandscape || isShortHeight) ? 216.0 : 276.0;
                  final double whaleArtSize =
                      (isCompactLandscape || isShortHeight) ? 124.0 : 156.0;

                  final infoColumn = _buildGreetingAndStatus(
                    firstName: firstName,
                    isCompletedToday: isCompletedToday,
                    pendingOfflineCount: auth.pendingOfflineCount,
                    isGuest: auth.isGuest,
                  );

                  final whaleStage = _buildWhaleStage(
                    stageSize: stageSize,
                    whaleArtSize: whaleArtSize,
                    isCompletedToday: isCompletedToday,
                    palette: palette,
                    companionId: auth.activeCompanion,
                  );

                  final footerAction = _buildBottomActionArea(
                    isCompletedToday: isCompletedToday,
                    showAccessibleOneTap: showAccessibleOneTap,
                  );

                  if (isCompactLandscape) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  infoColumn,
                                  const SizedBox(height: 14),
                                  footerAction,
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Center(child: whaleStage),
                        ],
                      ),
                    );
                  }

                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 12,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - 24).clamp(
                          0.0,
                          double.infinity,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          infoColumn,
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: whaleStage,
                          ),
                          footerAction,
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // Surge transition veil isolated inside its own AnimatedBuilder
            AnimatedBuilder(
              animation: Listenable.merge([_chargeCtrl, _surgeCtrl]),
              builder: (context, _) {
                final charge = _chargeCtrl.value;
                final surge = Curves.easeInExpo.transform(_surgeCtrl.value);
                if (charge <= 0.01 && surge <= 0.0) {
                  return const SizedBox.shrink();
                }
                return Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment.center,
                          radius: (1.25 - 0.55 * surge).clamp(0.35, 1.5),
                          colors: [
                            palette.accentColor.withValues(
                              alpha: (0.12 * charge + 0.30 * surge).clamp(
                                0.0,
                                0.65,
                              ),
                            ),
                            palette.bottomColor.withValues(
                              alpha: (0.35 * charge + 0.65 * surge).clamp(
                                0.0,
                                1.0,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGreetingAndStatus({
    required String firstName,
    required bool isCompletedToday,
    required int pendingOfflineCount,
    required bool isGuest,
  }) {
    return AnimatedBuilder(
      animation: Listenable.merge([_chargeCtrl, _surgeCtrl]),
      builder: (context, _) {
        final charge = Curves.easeInOutCubic.transform(_chargeCtrl.value);
        final surge = Curves.easeInExpo.transform(_surgeCtrl.value);
        final opacity = (1.0 - (charge * 0.68) - (surge * 0.32)).clamp(
          0.0,
          1.0,
        );

        String subtitle = isCompletedToday
            ? 'Your Red Whale is sleeping peacefully under the moonlight.'
            : "Press & hold the Red Whale to dive into today's quest";
        if (!isCompletedToday && _chargeCtrl.value > 0.05) {
          subtitle = 'Keep holding… bioluminescent waves are rising';
        }

        return Opacity(
          opacity: opacity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isCompletedToday
                          ? const Color(0xFF27AE60).withValues(alpha: 0.20)
                          : Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isCompletedToday
                            ? const Color(0xFF2ECC71).withValues(alpha: 0.48)
                            : Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isCompletedToday
                                ? const Color(0xFF2ECC71)
                                : AppTheme.whaleLight,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            isCompletedToday
                                ? 'All Set Today · Next Wave in $_formattedMidnightCountdown'
                                : "Today's Mindful Wave Ready",
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (pendingOfflineCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.amber.withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Text(
                        '☁️ Queued to sync online',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                isGuest ? 'Welcome, Explorer' : 'Hi, $firstName',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.cardWhite,
                  fontWeight: FontWeight.w800,
                  fontSize: 25,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _chargeCtrl.value > 0.08
                      ? Colors.white
                      : AppTheme.textMuted,
                  fontSize: 14,
                  height: 1.35,
                  fontWeight: _chargeCtrl.value > 0.08
                      ? FontWeight.w600
                      : FontWeight.w400,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildWhaleStage({
    required double stageSize,
    required double whaleArtSize,
    required bool isCompletedToday,
    required OceanThemePalette palette,
    required String? companionId,
  }) {
    return RepaintBoundary(
      child: IgnorePointer(
        ignoring: _isDrawerOpen,
        child: Semantics(
          button: true,
          label: isCompletedToday
              ? "Today's quest is completed. Activate to view today's wave pulse and Polaroid postcard."
              : "Hold or activate the Red Whale to reveal today's mindful quest.",
          onTap: isCompletedToday
              ? () => _navigateToDailyTask(skipSurgeAnimation: true)
              : _triggerInstantAccessibleDive,
          onLongPress: _triggerInstantAccessibleDive,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) => _onWhalePointerDown(e, isCompletedToday),
            onPointerUp: (e) =>
                _onWhalePointerUpOrCancel(e.pointer, isCompletedToday),
            onPointerCancel: (e) =>
                _onWhalePointerUpOrCancel(e.pointer, isCompletedToday),
            child: WhaleAnimationCoordinator(
              child: AnimatedBuilder(
                animation: Listenable.merge([_chargeCtrl, _surgeCtrl]),
                builder: (context, _) {
                  final charge = Curves.easeInOutCubic.transform(
                    _chargeCtrl.value,
                  );
                  final surge = Curves.easeInExpo.transform(_surgeCtrl.value);
                  final approachScale = 1.0 + (0.68 * charge);
                  final totalScale = approachScale + (7.5 * surge);
                  final verticalShift = (-12.0 * charge) + (8.0 * surge);

                  return SizedBox(
                    width: stageSize,
                    height: stageSize,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        Opacity(
                          opacity: (1.0 - surge * 1.3).clamp(0.0, 1.0),
                          child: CustomPaint(
                            size: Size(stageSize, stageSize),
                            painter: _BioluminescentRipplePainter(
                              charge: _chargeCtrl.value,
                              accentColor: palette.accentColor,
                              oceanMid: palette.midColor,
                              isSleeping: isCompletedToday,
                            ),
                          ),
                        ),
                        if (companionId != null && surge < 0.1)
                          Positioned(
                            right: stageSize * 0.08,
                            bottom: stageSize * 0.14,
                            child: Opacity(
                              opacity: (1.0 - charge).clamp(0.0, 1.0),
                              child: ReefCompanionVector(
                                companionId: companionId,
                                size: 48,
                              ),
                            ),
                          ),
                        Transform.translate(
                          offset: Offset(0, verticalShift),
                          child: Transform.scale(
                            scale: totalScale,
                            child: RedWhaleVectorIllustration(
                              size: whaleArtSize,
                              isSleeping: isCompletedToday,
                              showWaterSpout: charge > 0.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomActionArea({
    required bool isCompletedToday,
    required bool showAccessibleOneTap,
  }) {
    if (isCompletedToday) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50, maxWidth: 340),
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: Colors.white.withValues(alpha: 0.10),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.24)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          onPressed: () => _navigateToDailyTask(skipSurgeAnimation: true),
          icon: const Icon(Icons.photo_filter_rounded, size: 19),
          label: const Text(
            "View Wave Pulse & Polaroid Postcard",
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
          ),
        ),
      );
    }

    if (showAccessibleOneTap) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52, maxWidth: 320),
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.whaleCrimson,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          onPressed: _triggerInstantAccessibleDive,
          icon: const Icon(Icons.auto_awesome_rounded, size: 19),
          label: const Text(
            "Reveal Today's Quest",
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.touch_app_outlined, size: 16, color: AppTheme.textMuted),
          SizedBox(width: 8),
          Flexible(
            child: Text(
              'Hold the Red Whale to dive in',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BioluminescentRipplePainter extends CustomPainter {
  final double charge;
  final Color accentColor;
  final Color oceanMid;
  final bool isSleeping;

  const _BioluminescentRipplePainter({
    required this.charge,
    required this.accentColor,
    required this.oceanMid,
    required this.isSleeping,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseR = size.width * 0.40;

    final outerHalo = Paint()
      ..color = oceanMid.withValues(alpha: isSleeping ? 0.18 : 0.28)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, baseR + (12 * charge), outerHalo);

    final innerHalo = Paint()
      ..color = accentColor.withValues(
        alpha: isSleeping ? 0.08 : (0.12 + 0.14 * charge),
      )
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, baseR * 0.78 + (8 * charge), innerHalo);

    if (charge > 0.01) {
      for (int i = 0; i < 3; i++) {
        final phase = ((charge * 1.9) + (i * 0.33)) % 1.0;
        final r = (baseR * 0.70) + (phase * baseR * 0.75);
        final alpha = ((1.0 - phase) * 0.50 * math.min(1.0, charge * 2.4))
            .clamp(0.0, 1.0);
        final ripplePaint = Paint()
          ..color = accentColor.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4;
        canvas.drawCircle(center, r, ripplePaint);
      }

      final arcRadius = baseR * 1.06;
      canvas.drawCircle(
        center,
        arcRadius,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.0,
      );

      final arcRect = Rect.fromCircle(center: center, radius: arcRadius);
      canvas.drawArc(
        arcRect,
        -math.pi / 2,
        2 * math.pi * charge,
        false,
        Paint()
          ..color = AppTheme.whaleLight
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BioluminescentRipplePainter oldDelegate) {
    return oldDelegate.charge != charge ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.isSleeping != isSleeping;
  }
}

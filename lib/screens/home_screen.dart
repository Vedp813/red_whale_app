import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/task_model.dart';
import '../models/user_model.dart';
import '../provider/auth_provider_signin.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_drawer.dart';
import '../widgets/header.dart';
import '../widgets/tosty.dart';
import 'task_screen.dart';

class _DailyFetchOutcome {
  final String token;
  final TaskModel? task;
  final bool alreadyDone;
  final Object? error;

  const _DailyFetchOutcome({
    required this.token,
    this.task,
    this.alreadyDone = false,
    this.error,
  });
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // Idle calm breathing pulse
  late final AnimationController _pulseCtrl;
  late final Animation<double> _idleBreathScale;

  // Hold-to-approach controller (0.0 -> 1.0 over ~1.05s while finger is held)
  late final AnimationController _chargeCtrl;

  // Full-screen "whale rushing right toward you" dive controller (0.0 -> 1.0)
  late final AnimationController _surgeCtrl;

  int? _activePointerId;
  DateTime? _pressStartedAt;
  int _lastHapticMilestone = 0;
  bool _awaitingServerAfterCharge = false;
  bool _isSurgingToPage = false;
  bool _isDrawerOpen = false;
  Future<_DailyFetchOutcome?>? _inflightFetch;

  @override
  void initState() {
    super.initState();

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _idleBreathScale = Tween<double>(begin: 0.96, end: 1.04).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );

    _chargeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
      reverseDuration: const Duration(milliseconds: 420),
    )
      ..addListener(_onChargeTick)
      ..addStatusListener(_onChargeStatus);

    _surgeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _chargeCtrl.dispose();
    _surgeCtrl.dispose();
    super.dispose();
  }

  void _onChargeTick() {
    if (_chargeCtrl.status != AnimationStatus.forward) return;
    final v = _chargeCtrl.value;
    if (v >= 0.82 && _lastHapticMilestone < 3) {
      _lastHapticMilestone = 3;
      HapticFeedback.mediumImpact();
    } else if (v >= 0.52 && _lastHapticMilestone < 2) {
      _lastHapticMilestone = 2;
      HapticFeedback.lightImpact();
    } else if (v >= 0.22 && _lastHapticMilestone < 1) {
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

  void _onWhalePointerDown(PointerDownEvent event) {
    if (_isDrawerOpen || _isSurgingToPage || _awaitingServerAfterCharge) return;
    if (_activePointerId != null) return;

    _activePointerId = event.pointer;
    _pressStartedAt = DateTime.now();
    _lastHapticMilestone = 0;
    HapticFeedback.lightImpact();

    // Start prefetching today's task immediately while the whale swims closer!
    _inflightFetch ??= _prefetchDailyTask();
    _chargeCtrl.forward();
  }

  void _onWhalePointerUpOrCancel(int pointerId) {
    if (_activePointerId != pointerId) return;
    _activePointerId = null;

    if (_isSurgingToPage ||
        _awaitingServerAfterCharge ||
        _chargeCtrl.status == AnimationStatus.completed) {
      return;
    }

    final heldMs = _pressStartedAt != null
        ? DateTime.now().difference(_pressStartedAt!).inMilliseconds
        : 0;
    _chargeCtrl.reverse();

    if (heldMs < 260 && !_isDrawerOpen && mounted) {
      showTosty(
        context,
        'Press & hold the whale until it swims right up to you!',
        type: TostyType.info,
      );
    }
  }

  Future<_DailyFetchOutcome?> _prefetchDailyTask() async {
    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
    final token = await auth.getFreshIdToken() ?? auth.idToken;
    if (token == null || token.isEmpty) {
      return const _DailyFetchOutcome(
        token: '',
        error: 'Not signed in',
      );
    }

    try {
      final UserModel user = await ApiService.fetchLoginInfo(token);
      auth.setUser(
        idToken: token,
        email: user.email ?? auth.email,
        displayName: auth.displayName,
        photoUrl: auth.photoUrl,
        credits: user.fishCoins,
        streak: user.streak,
        maxStreak: user.maxStreak,
        curTaskId: user.curTaskId,
        curTaskStatus: user.curTaskStatus,
      );

      if (user.curTaskStatus.toUpperCase() != 'NOT_DONE') {
        return _DailyFetchOutcome(token: token, alreadyDone: true);
      }

      final TaskModel task = await ApiService.fetchTask(
        user.curTaskId,
        idToken: token,
      );
      return _DailyFetchOutcome(token: token, task: task);
    } catch (e) {
      return _DailyFetchOutcome(token: token, error: e);
    }
  }

  Future<void> _completeHoldAndDive() async {
    if (_isSurgingToPage || _isDrawerOpen) return;
    HapticFeedback.heavyImpact();

    final pending = _inflightFetch ?? _prefetchDailyTask();
    _inflightFetch = null;

    setState(() => _awaitingServerAfterCharge = true);
    final outcome = await pending;
    if (!mounted) return;
    setState(() => _awaitingServerAfterCharge = false);

    if (outcome == null || outcome.error != null) {
      _activePointerId = null;
      _chargeCtrl.reverse();
      showTosty(
        context,
        'Could not load task: ${outcome?.error ?? "Unknown error"}',
        type: TostyType.error,
      );
      return;
    }

    // Surge the whale all the way across the screen right toward the user!
    setState(() => _isSurgingToPage = true);
    await _surgeCtrl.forward(from: 0);
    if (!mounted) return;

    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 360),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (context, animation, secondaryAnimation) {
          return DailyTaskScreen(
            task: outcome.task,
            token: outcome.token,
            alreadyCompletedToday: outcome.alreadyDone,
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 1.06, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );

    if (!mounted) return;
    _activePointerId = null;
    _surgeCtrl.reset();
    _chargeCtrl.reset();
    setState(() => _isSurgingToPage = false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProviderSignIn>(context);
    final rawName = (auth.displayName ?? '').trim();
    final displayName = rawName.isNotEmpty ? rawName : 'Explorer';
    final photo = auth.photoUrl;
    final firstName = displayName.split(' ').first;

    // Scaffold sits at the root so its solid AppDrawer & modal scrim always render
    // ABOVE the body (and tapping outside the drawer cleanly dismisses back to Home),
    // while `extendBodyBehindAppBar: true` lets the whale rush across the entire screen!
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppTheme.oceanDeep,
      extendBodyBehindAppBar: true,
      drawerScrimColor: Colors.black.withValues(alpha: 0.62),
      onDrawerChanged: (isOpened) {
        setState(() => _isDrawerOpen = isOpened);
        if (isOpened) {
          _activePointerId = null;
          _chargeCtrl.reset();
        }
      },
      drawer: AppDrawer(
        auth: auth,
        photo: photo,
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
            photoUrl: photo,
            displayName: displayName,
            title: 'Red Whale',
            streak: auth.streak,
            maxStreak: auth.maxStreak,
            coins: auth.credits,
            onMenu: () => _scaffoldKey.currentState?.openDrawer(),
          ),
        ),
      ),
      body: AnimatedBuilder(
        animation: Listenable.merge([_pulseCtrl, _chargeCtrl, _surgeCtrl]),
        builder: (context, _) {
          final charge = Curves.easeInOutCubic.transform(_chargeCtrl.value);
          final surge = Curves.easeInExpo.transform(_surgeCtrl.value);

          final uiChromeOpacity =
              (1.0 - (charge * 0.68) - (surge * 0.32)).clamp(0.0, 1.0);

          final idleFactor = _idleBreathScale.value * (1.0 - charge) + charge;
          final approachScale = 1.0 + (0.78 * charge);
          final rushScale = approachScale + (9.8 * surge);
          final totalWhaleScale = idleFactor * rushScale;
          final whaleVerticalOffset = (-14.0 * charge) + (10.0 * surge);

          String subtitleCopy =
              "Press & hold the whale to dive into today's task";
          if (_awaitingServerAfterCharge) {
            subtitleCopy = 'Surfacing from the deep ocean…';
          } else if (_chargeCtrl.value > 0.05) {
            subtitleCopy = 'Keep holding… the whale is swimming toward you';
          }

          final isCompletedToday =
              auth.curTaskStatus.toUpperCase() == 'DONE';

          return DecoratedBox(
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
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Greeting, daily status badge & bottom hint layer
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: 10),
                        Opacity(
                          opacity: uiChromeOpacity,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isCompletedToday
                                  ? const Color(0xFF27AE60)
                                      .withValues(alpha: 0.18)
                                  : Colors.white.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isCompletedToday
                                    ? const Color(0xFF2ECC71)
                                        .withValues(alpha: 0.45)
                                    : Colors.white.withValues(alpha: 0.16),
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
                                Text(
                                  isCompletedToday
                                      ? "Today's Quest Completed"
                                      : "Today's Quest Ready",
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Opacity(
                          opacity: uiChromeOpacity,
                          child: Text(
                            'Hi, $firstName',
                            style: const TextStyle(
                              color: AppTheme.cardWhite,
                              fontWeight: FontWeight.w800,
                              fontSize: 26,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: Text(
                          subtitleCopy,
                          key: ValueKey(subtitleCopy),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _chargeCtrl.value > 0.08
                                ? Colors.white
                                : AppTheme.textMuted,
                            fontSize: 14,
                            fontWeight: _chargeCtrl.value > 0.08
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                        const Spacer(),
                        const Flexible(
                          flex: 3,
                          child: SizedBox(width: 280, height: 280),
                        ),
                        const Spacer(),
                      Opacity(
                        opacity: uiChromeOpacity,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 24),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.touch_app_outlined,
                                size: 16,
                                color: AppTheme.textMuted,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Hold the whale for your daily task',
                                style: TextStyle(
                                  color: AppTheme.textMuted,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Deep-ocean crimson immersion veil as the whale rushes toward the user
              if (charge > 0.01 || surge > 0.0)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment.center,
                          radius: (1.25 - 0.55 * surge).clamp(0.35, 1.5),
                          colors: [
                            AppTheme.whaleCrimson.withValues(
                              alpha: (0.14 * charge + 0.42 * surge)
                                  .clamp(0.0, 0.7),
                            ),
                            const Color(0xFF062637).withValues(
                              alpha: (0.38 * charge + 0.62 * surge)
                                  .clamp(0.0, 1.0),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              // Center Unclipped Whale Stage — stays underneath Scaffold's Drawer when open!
              Align(
                alignment: Alignment.center,
                child: IgnorePointer(
                  ignoring: _isDrawerOpen,
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: _onWhalePointerDown,
                    onPointerUp: (e) => _onWhalePointerUpOrCancel(e.pointer),
                    onPointerCancel: (e) =>
                        _onWhalePointerUpOrCancel(e.pointer),
                    child: SizedBox(
                      width: 300,
                      height: 300,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          Opacity(
                            opacity: (1.0 - surge * 1.4).clamp(0.0, 1.0),
                            child: CustomPaint(
                              size: const Size(290, 290),
                              painter: _OceanSonarChargePainter(
                                charge: _chargeCtrl.value,
                                pulse: _pulseCtrl.value,
                                awaitingServer: _awaitingServerAfterCharge,
                              ),
                            ),
                          ),
                          if (_awaitingServerAfterCharge)
                            const SizedBox(
                              width: 248,
                              height: 248,
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                color: AppTheme.whaleLight,
                              ),
                            ),
                          Transform.translate(
                            offset: Offset(0, whaleVerticalOffset),
                            child: Transform.scale(
                              scale: totalWhaleScale,
                              child: Opacity(
                                opacity: (1.0 - (surge * 0.25)).clamp(0.0, 1.0),
                                child: Container(
                                  width: 164,
                                  height: 164,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    boxShadow: charge > 0.02
                                        ? [
                                            BoxShadow(
                                              color: Colors.black.withValues(
                                                alpha: (0.28 * charge)
                                                    .clamp(0.0, 0.45),
                                              ),
                                              blurRadius: 24 + (32 * charge),
                                              offset:
                                                  Offset(0, 10 + (12 * charge)),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Image.asset(
                                    'assets/logo.png',
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, _, _) => const Icon(
                                      Icons.phishing_rounded,
                                      size: 100,
                                      color: AppTheme.whaleCrimson,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Final cross-dissolve veil matching DailyTaskScreen background
              if (surge > 0.55)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ColoredBox(
                      color: const Color(0xFF072C3F).withValues(
                        alpha: ((surge - 0.55) / 0.45).clamp(0.0, 1.0),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
        },
      ),
    );
  }
}

class _OceanSonarChargePainter extends CustomPainter {
  final double charge;
  final double pulse;
  final bool awaitingServer;

  const _OceanSonarChargePainter({
    required this.charge,
    required this.pulse,
    required this.awaitingServer,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    final outerHaloPaint = Paint()
      ..color = AppTheme.oceanMid.withValues(alpha: 0.28 + 0.08 * pulse)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 120 + (14 * charge), outerHaloPaint);

    final innerHaloPaint = Paint()
      ..color = AppTheme.oceanMid.withValues(alpha: 0.22 + 0.12 * charge)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 96 + (10 * charge), innerHaloPaint);

    if (charge > 0.01) {
      for (int i = 0; i < 3; i++) {
        final wavePhase = ((charge * 1.8) + (i * 0.33)) % 1.0;
        final waveRadius = 85.0 + (wavePhase * 95.0);
        final waveAlpha =
            ((1.0 - wavePhase) * 0.38 * math.min(1.0, charge * 2.5))
                .clamp(0.0, 1.0);
        final wavePaint = Paint()
          ..color = AppTheme.whaleLight.withValues(alpha: waveAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2;
        canvas.drawCircle(center, waveRadius, wavePaint);
      }

      const arcRadius = 126.0;
      final trackPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0;
      canvas.drawCircle(center, arcRadius, trackPaint);

      if (!awaitingServer) {
        final arcRect = Rect.fromCircle(center: center, radius: arcRadius);
        final arcPaint = Paint()
          ..color = AppTheme.whaleLight
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.5
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(
          arcRect,
          -math.pi / 2,
          2 * math.pi * charge,
          false,
          arcPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _OceanSonarChargePainter oldDelegate) {
    return oldDelegate.charge != charge ||
        oldDelegate.pulse != pulse ||
        oldDelegate.awaitingServer != awaitingServer;
  }
}

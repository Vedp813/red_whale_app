import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../models/task_model.dart';
import '../models/user_model.dart';
import '../provider/auth_provider_signin.dart';
import '../theme/app_theme.dart';
import 'task_screen.dart';
import '../widgets/app_drawer.dart';
import '../widgets/header.dart';
import '../widgets/tosty.dart';


class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin {
  // Breathing pulse animation
  late final AnimationController _pulse;
  late final Animation<double>    _scale;

  // Ripple / "portal opening" animation on long-press
  late final AnimationController _ripple;
  late final Animation<double>    _rippleScale;
  late final Animation<double>    _rippleOpacity;

  bool _loadingTask = false;

  @override
  void initState() {
    super.initState();

    // Breathing pulse
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
    _scale = Tween<double>(begin: 0.96, end: 1.04).animate(
      CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
    );

    // Ripple burst — plays forward on press, resets after
    _ripple = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _rippleScale = Tween<double>(begin: 0.6, end: 3.2).animate(
      CurvedAnimation(parent: _ripple, curve: Curves.easeOut),
    );
    _rippleOpacity = Tween<double>(begin: 0.55, end: 0.0).animate(
      CurvedAnimation(parent: _ripple, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _pulse.dispose();
    _ripple.dispose();
    super.dispose();
  }

  // ── Long-press handler ───────────────────────
  Future<void> _handleLongPress(BuildContext context) async {
    // Trigger ripple burst from center
    _ripple.forward(from: 0);
    HapticFeedback.mediumImpact();

    final auth  = Provider.of<AuthProviderSignIn>(context, listen: false);
    final token = auth.idToken;

    if (token == null) {
      _snack(context, 'Not signed in');
      return;
    }

    setState(() => _loadingTask = true);
    try {
      final UserModel user = await ApiService.fetchLoginInfo(token);

      if (user.curTaskStatus.toUpperCase() != 'NOT_DONE') {
        if (context.mounted) _showAllSetSheet(context);
        return;
      }

      final TaskModel task = await ApiService.fetchTask(
        user.curTaskId,
        idToken: token,
      );

      if (context.mounted) _showTaskSheet(context, task, token);
    } catch (e) {
      if (context.mounted) _snack(context, 'Error: $e');
    } finally {
      if (mounted) setState(() => _loadingTask = false);
    }
  }

  void _snack(BuildContext ctx, String msg) => showTosty(ctx, msg, type: TostyType.info);

  void _showAllSetSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const AllSetSheet(),
    );
  }

  void _showTaskSheet(BuildContext context, TaskModel task, String token) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => TaskSheet(task: task, token: token),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth        = Provider.of<AuthProviderSignIn>(context);
    final displayName = auth.displayName ?? 'User';
    final photo       = auth.photoUrl;
    final firstName   = displayName.split(' ').first;

    // Debug: print the current Firebase ID token to console in debug builds only
    if (kDebugMode) debugPrint('Firebase ID token: ${auth.idToken}');

    return Scaffold(
      backgroundColor: AppTheme.oceanDeep,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: Builder(builder: (ctx) {
          return Header(
            photoUrl: photo,
            title: 'Red Whale',
            streak: (auth.streak ?? 0) as int,
            maxStreak: (auth.maxStreak ?? 0) as int,
            coins: (auth.credits ?? 0) as int,
            onMenu: () => Scaffold.of(ctx).openDrawer(),
          );
        }),
      ),
      drawer: AppDrawer(auth: auth, photo: photo, displayName: displayName),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Align(
            alignment: Alignment.topCenter,
            child: Column(
              mainAxisSize: MainAxisSize.max,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
              const SizedBox(height: 4),
              Text(
                'Hi, $firstName',
                style: const TextStyle(
                  color: AppTheme.cardWhite,
                  fontWeight: FontWeight.w700,
                  fontSize: 22,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Long-press the whale to see today\'s task',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textMuted, fontSize: 14),
              ),

              const Spacer(flex: 1),

              // ── Whale + ripple effect ──
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _snack(context, 'Keep pressing the whale to fetch today\'s task'),
                onLongPress: () => _handleLongPress(context),
                child: SizedBox(
                  width: 260,
                  height: 260,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // ── Expanding ripple ring (plays on long-press) ──
                      AnimatedBuilder(
                        animation: _ripple,
                        builder: (_, __) {
                          return Opacity(
                            opacity: _rippleOpacity.value,
                            child: Transform.scale(
                              scale: _rippleScale.value,
                              child: Container(
                                width: 130,
                                height: 130,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppTheme.whaleCrimson,
                                        width: 3,
                                      ),
                                    ),
                              ),
                            ),
                          );
                        },
                      ),

                      // ── Outer glow halo ──
                      Container(
                        width: 240,
                        height: 240,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppTheme.oceanMid.withOpacity(0.30),
                        ),
                      ),
                      // ── Inner halo ──
                      Container(
                        width: 200,
                        height: 200,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppTheme.oceanMid.withOpacity(0.20),
                        ),
                      ),

                      // ── Loading ring — replaces top-right spinner ──
                      if (_loadingTask)
                        SizedBox(
                          width: 220,
                          height: 220,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            backgroundColor: Colors.white12,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppTheme.whaleCrimson.withOpacity(0.7),
                            ),
                          ),
                        ),

                      // ── Breathing whale ──
                      ScaleTransition(
                        scale: _scale,
                        child: SizedBox(
                          width: 160,
                          height: 160,
                          child: Image.asset(
                            'assets/logo.png',
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.phishing_rounded,
                              size: 100,
                              color: AppTheme.whaleCrimson,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const Spacer(flex: 1),

              // ── Loading label — centered, replaces top-right indicator ──
              AnimatedOpacity(
                opacity: _loadingTask ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 300),
                child: const Text(
                  'Fetching your task…',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),

              const Spacer(flex: 3),

              // ── Bottom hint pill — centered ──
              Container(
                margin: const EdgeInsets.only(bottom: 28),
                padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 11),
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.touch_app_outlined, size: 16, color: AppTheme.textMuted),
                    SizedBox(width: 8),
                    Text('Hold the whale for your daily task', style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
                  ],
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

// Drawer, avatar and task bottom-sheet implementations moved to separate widgets/screens.

// ─────────────────────────────────────────────
//  Next Screen (placeholder)
// ─────────────────────────────────────────────
class NextScreen extends StatelessWidget {
  const NextScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.oceanDeep,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppTheme.cardWhite),
        title: const Text('Next Page',
            style: TextStyle(color: AppTheme.cardWhite)),
      ),
      body: const Center(
        child: Text(
          'You reached the next page!',
          style: TextStyle(color: AppTheme.cardWhite, fontSize: 18),
        ),
      ),
    );
  }
}
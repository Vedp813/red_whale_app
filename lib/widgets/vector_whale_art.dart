import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Enforces `0 FPS` idle CPU discipline and honors OS Accessibility Reduced Motion.
/// Runs a single 1.2s entrance settle animation, then stops all tickers completely until tapped!
class WhaleAnimationCoordinator extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPlayfulTap;

  const WhaleAnimationCoordinator({
    super.key,
    required this.child,
    this.onPlayfulTap,
  });

  @override
  State<WhaleAnimationCoordinator> createState() =>
      _WhaleAnimationCoordinatorState();
}

class _WhaleAnimationCoordinatorState extends State<WhaleAnimationCoordinator>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
      value: 0.0,
    );
    // Run a single smooth entrance settle — NEVER repeat infinitely while idle!
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_reduceMotion) {
        _controller.value = 1.0;
      } else {
        _controller.forward();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      _controller.value = 1.0;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 1.0;
    }
  }

  void triggerPlayfulBounceOnTap() {
    HapticFeedback.lightImpact();
    widget.onPlayfulTap?.call();
    if (_reduceMotion) return;
    _controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: triggerPlayfulBounceOnTap,
        child: AnimatedBuilder(
          animation: CurvedAnimation(
            parent: _controller,
            curve: Curves.easeOutBack,
          ),
          builder: (_, child) => Transform.translate(
            offset: Offset(0, (1.0 - _controller.value) * 16.0),
            child: child,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Pure vector (<12 KB source, 0 KB raster bloat) studio illustration of the Red Whale.
class RedWhaleVectorIllustration extends StatelessWidget {
  final double size;
  final bool isSleeping;
  final bool showWaterSpout;

  const RedWhaleVectorIllustration({
    super.key,
    this.size = 132,
    this.isSleeping = false,
    this.showWaterSpout = false,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RedWhaleVectorPainter(
            isSleeping: isSleeping,
            showWaterSpout: showWaterSpout,
          ),
        ),
      ),
    );
  }
}

class _RedWhaleVectorPainter extends CustomPainter {
  final bool isSleeping;
  final bool showWaterSpout;

  const _RedWhaleVectorPainter({
    required this.isSleeping,
    required this.showWaterSpout,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final outlinePaint = Paint()
      ..color = const Color(0xFF1D1016)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.032
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final crimsonBody = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isSleeping
            ? const [Color(0xFFC83448), Color(0xFF9F1F30)]
            : const [Color(0xFFEB3B52), AppTheme.whaleCrimson],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    final darkerFinPaint = Paint()
      ..color = const Color(0xFFC42437)
      ..style = PaintingStyle.fill;

    final creamBellyPaint = Paint()
      ..color = const Color(0xFFFBE9DC)
      ..style = PaintingStyle.fill;

    // Back pectoral flipper
    final backFin = Path()
      ..moveTo(w * 0.62, h * 0.64)
      ..quadraticBezierTo(w * 0.69, h * 0.80, w * 0.60, h * 0.81)
      ..quadraticBezierTo(w * 0.53, h * 0.81, w * 0.54, h * 0.66)
      ..close();
    canvas.drawPath(backFin, darkerFinPaint);
    canvas.drawPath(backFin, outlinePaint);

    // Main rounded whale silhouette + tail fluke
    final body = Path()
      ..moveTo(w * 0.34, h * 0.65)
      // Tail peduncle curving up left
      ..quadraticBezierTo(w * 0.22, h * 0.64, w * 0.18, h * 0.53)
      // Left tail fluke
      ..quadraticBezierTo(w * 0.07, h * 0.51, w * 0.06, h * 0.44)
      ..quadraticBezierTo(w * 0.14, h * 0.43, w * 0.19, h * 0.47)
      // Right tail fluke
      ..quadraticBezierTo(w * 0.24, h * 0.41, w * 0.31, h * 0.42)
      ..quadraticBezierTo(w * 0.30, h * 0.50, w * 0.24, h * 0.53)
      // Smooth arch up to cheerful round head
      ..quadraticBezierTo(w * 0.28, h * 0.60, w * 0.37, h * 0.50)
      ..cubicTo(w * 0.46, h * 0.31, w * 0.78, h * 0.29, w * 0.88, h * 0.47)
      ..quadraticBezierTo(w * 0.94, h * 0.59, w * 0.87, h * 0.66)
      ..quadraticBezierTo(w * 0.74, h * 0.68, w * 0.34, h * 0.65)
      ..close();

    canvas.drawPath(body, crimsonBody);

    // Cream belly patch along lower jaw
    final belly = Path()
      ..moveTo(w * 0.51, h * 0.66)
      ..quadraticBezierTo(w * 0.69, h * 0.59, w * 0.87, h * 0.65)
      ..quadraticBezierTo(w * 0.72, h * 0.69, w * 0.51, h * 0.66)
      ..close();
    canvas.drawPath(belly, creamBellyPaint);
    canvas.drawPath(belly, outlinePaint);

    // Subtle dorsal glossy highlight
    final glossPaint = Paint()
      ..color = Colors.white.withValues(alpha: isSleeping ? 0.10 : 0.18)
      ..style = PaintingStyle.fill;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.63, h * 0.40),
        width: w * 0.24,
        height: h * 0.065,
      ),
      glossPaint,
    );

    canvas.drawPath(body, outlinePaint);

    // Front pectoral flipper overlapping belly
    final frontFin = Path()
      ..moveTo(w * 0.51, h * 0.61)
      ..quadraticBezierTo(w * 0.55, h * 0.79, w * 0.46, h * 0.81)
      ..quadraticBezierTo(w * 0.39, h * 0.80, w * 0.43, h * 0.63)
      ..close();
    canvas.drawPath(frontFin, darkerFinPaint);
    canvas.drawPath(frontFin, outlinePaint);

    // Eyes & Smile
    final eyePaint = Paint()
      ..color = const Color(0xFF1D1016)
      ..style = PaintingStyle.fill;

    if (isSleeping) {
      final sleepEyePaint = Paint()
        ..color = const Color(0xFF1D1016)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.028
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(w * 0.58, h * 0.51),
          width: w * 0.065,
          height: h * 0.045,
        ),
        0.15,
        math.pi - 0.3,
        false,
        sleepEyePaint,
      );
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(w * 0.81, h * 0.51),
          width: w * 0.065,
          height: h * 0.045,
        ),
        0.15,
        math.pi - 0.3,
        false,
        sleepEyePaint,
      );

      // Gentle sleeping smile
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(w * 0.70, h * 0.54),
          width: w * 0.08,
          height: h * 0.045,
        ),
        0.2,
        math.pi - 0.4,
        false,
        sleepEyePaint,
      );

      // Peaceful moonlit Zzz bubbles
      final zPaint = Paint()
        ..color = const Color(0xFFB3E5FC).withValues(alpha: 0.82)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.022
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      _drawZ(canvas, Offset(w * 0.77, h * 0.23), w * 0.055, zPaint);
      _drawZ(canvas, Offset(w * 0.85, h * 0.14), w * 0.075, zPaint);
    } else {
      // Awake expressive eyes with specular catchlight
      final leftEye = Rect.fromCenter(
        center: Offset(w * 0.58, h * 0.51),
        width: w * 0.042,
        height: h * 0.070,
      );
      final rightEye = Rect.fromCenter(
        center: Offset(w * 0.82, h * 0.51),
        width: w * 0.042,
        height: h * 0.070,
      );
      canvas.drawOval(leftEye, eyePaint);
      canvas.drawOval(rightEye, eyePaint);

      final catchlight = Paint()..color = Colors.white;
      canvas.drawCircle(Offset(w * 0.576, h * 0.495), w * 0.011, catchlight);
      canvas.drawCircle(Offset(w * 0.816, h * 0.495), w * 0.011, catchlight);

      // Rosy cheeks
      final blushPaint = Paint()
        ..color = const Color(0xFFFF8A9B).withValues(alpha: 0.45);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.54, h * 0.56),
          width: w * 0.05,
          height: h * 0.028,
        ),
        blushPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.85, h * 0.56),
          width: w * 0.05,
          height: h * 0.028,
        ),
        blushPaint,
      );

      // Happy open grin
      final smile = Path()
        ..moveTo(w * 0.66, h * 0.53)
        ..quadraticBezierTo(w * 0.70, h * 0.59, w * 0.74, h * 0.53)
        ..close();
      canvas.drawPath(smile, Paint()..color = Colors.white);
      canvas.drawPath(smile, outlinePaint);
    }

    if (showWaterSpout && !isSleeping) {
      final spoutPaint = Paint()
        ..color = const Color(0xFF81D4FA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.026
        ..strokeCap = StrokeCap.round;

      final leftJet = Path()
        ..moveTo(w * 0.64, h * 0.31)
        ..quadraticBezierTo(w * 0.61, h * 0.19, w * 0.53, h * 0.21);
      final rightJet = Path()
        ..moveTo(w * 0.67, h * 0.31)
        ..quadraticBezierTo(w * 0.70, h * 0.19, w * 0.78, h * 0.21);
      canvas.drawPath(leftJet, spoutPaint);
      canvas.drawPath(rightJet, spoutPaint);
    }
  }

  void _drawZ(Canvas canvas, Offset topLeft, double s, Paint paint) {
    final p = Path()
      ..moveTo(topLeft.dx, topLeft.dy)
      ..lineTo(topLeft.dx + s, topLeft.dy)
      ..lineTo(topLeft.dx, topLeft.dy + s)
      ..lineTo(topLeft.dx + s, topLeft.dy + s);
    canvas.drawPath(p, paint);
  }

  @override
  bool shouldRepaint(covariant _RedWhaleVectorPainter oldDelegate) {
    return oldDelegate.isSleeping != isSleeping ||
        oldDelegate.showWaterSpout != showWaterSpout;
  }
}

/// Crisp vector Reef Companions unlocked in the Ocean Sanctuary (`sea_turtle`, `manta_ray`, `sea_otter`).
class ReefCompanionVector extends StatelessWidget {
  final String companionId;
  final double size;

  const ReefCompanionVector({
    super.key,
    required this.companionId,
    this.size = 46,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _ReefCompanionPainter(companionId: companionId),
        ),
      ),
    );
  }
}

class _ReefCompanionPainter extends CustomPainter {
  final String companionId;
  const _ReefCompanionPainter({required this.companionId});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    if (companionId == 'sea_turtle') {
      final finPaint = Paint()..color = const Color(0xFF4DB6AC);
      final shellPaint = Paint()..color = const Color(0xFF26A69A);
      final shellRim = Paint()
        ..color = const Color(0xFFB2DFDB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.05;

      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.78, h * 0.48),
          width: w * 0.24,
          height: h * 0.18,
        ),
        finPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.50, h * 0.28),
          width: w * 0.20,
          height: h * 0.28,
        ),
        finPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.48, h * 0.72),
          width: w * 0.20,
          height: h * 0.26,
        ),
        finPaint,
      );
      final shellRect = Rect.fromCenter(
        center: Offset(w * 0.46, h * 0.50),
        width: w * 0.52,
        height: h * 0.40,
      );
      canvas.drawOval(shellRect, shellPaint);
      canvas.drawOval(shellRect, shellRim);
      canvas.drawCircle(
        Offset(w * 0.83, h * 0.46),
        w * 0.03,
        Paint()..color = const Color(0xFF00251A),
      );
      return;
    }

    if (companionId == 'manta_ray') {
      final wing = Path()
        ..moveTo(w * 0.14, h * 0.52)
        ..quadraticBezierTo(w * 0.45, h * 0.14, w * 0.86, h * 0.44)
        ..quadraticBezierTo(w * 0.74, h * 0.52, w * 0.86, h * 0.60)
        ..quadraticBezierTo(w * 0.46, h * 0.86, w * 0.22, h * 0.56)
        ..lineTo(w * 0.05, h * 0.58)
        ..close();
      canvas.drawPath(wing, Paint()..color = const Color(0xFF4FC3F7));
      canvas.drawPath(
        wing,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.04,
      );
      canvas.drawCircle(
        Offset(w * 0.74, h * 0.47),
        w * 0.032,
        Paint()..color = const Color(0xFF051E34),
      );
      return;
    }

    // Playful Sea Otter
    final bodyPaint = Paint()..color = const Color(0xFFA1684A);
    final muzzlePaint = Paint()..color = const Color(0xFFE6C6B0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.48, h * 0.56),
          width: w * 0.68,
          height: h * 0.34,
        ),
        Radius.circular(w * 0.18),
      ),
      bodyPaint,
    );
    canvas.drawCircle(Offset(w * 0.72, h * 0.46), w * 0.19, bodyPaint);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.75, h * 0.50),
        width: w * 0.18,
        height: h * 0.13,
      ),
      muzzlePaint,
    );
    final dark = Paint()..color = const Color(0xFF2B1810);
    canvas.drawCircle(Offset(w * 0.69, h * 0.42), w * 0.028, dark);
    canvas.drawCircle(Offset(w * 0.80, h * 0.42), w * 0.028, dark);
    canvas.drawCircle(Offset(w * 0.75, h * 0.48), w * 0.032, dark);
  }

  @override
  bool shouldRepaint(covariant _ReefCompanionPainter oldDelegate) =>
      oldDelegate.companionId != companionId;
}

/// Crisp 4-color vector Google "G" emblem (0 KB asset bloat).
class GoogleGLogoVector extends StatelessWidget {
  final double size;
  const GoogleGLogoVector({super.key, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: const _GoogleGPainter()),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  const _GoogleGPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.19;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );

    Paint arcPaint(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Red top
    canvas.drawArc(rect, -2.45, 1.72, false, arcPaint(const Color(0xFFEA4335)));
    // Yellow left
    canvas.drawArc(rect, 2.35, 1.48, false, arcPaint(const Color(0xFFFBBC05)));
    // Green bottom
    canvas.drawArc(rect, 0.75, 1.62, false, arcPaint(const Color(0xFF34A853)));
    // Blue right + crossbar
    canvas.drawArc(rect, -0.15, 0.92, false, arcPaint(const Color(0xFF4285F4)));
    canvas.drawLine(
      Offset(size.width * 0.50, size.height * 0.50),
      Offset(size.width * 0.94, size.height * 0.50),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = stroke * 0.92
        ..strokeCap = StrokeCap.square,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Vector Fish Coin icon replacing the 1.2 MB MaterialDesignIcons font.
class FishCoinIcon extends StatelessWidget {
  final double size;
  final Color color;

  const FishCoinIcon({
    super.key,
    this.size = 17,
    this.color = Colors.amber,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _FishIconPainter(color: color)),
    );
  }
}

class _FishIconPainter extends CustomPainter {
  final Color color;
  const _FishIconPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()..color = color;

    final body = Path()
      ..moveTo(w * 0.28, h * 0.50)
      ..quadraticBezierTo(w * 0.54, h * 0.14, w * 0.92, h * 0.50)
      ..quadraticBezierTo(w * 0.54, h * 0.86, w * 0.28, h * 0.50)
      ..close();
    final tail = Path()
      ..moveTo(w * 0.31, h * 0.50)
      ..lineTo(w * 0.06, h * 0.24)
      ..lineTo(w * 0.06, h * 0.76)
      ..close();
    canvas.drawPath(body, paint);
    canvas.drawPath(tail, paint);
    canvas.drawCircle(
      Offset(w * 0.73, h * 0.45),
      w * 0.065,
      Paint()..color = const Color(0xFF072C3F),
    );
  }

  @override
  bool shouldRepaint(covariant _FishIconPainter oldDelegate) =>
      oldDelegate.color != color;
}

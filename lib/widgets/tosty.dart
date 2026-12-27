import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum TostyType { success, error, info, plain }

void showTosty(
  BuildContext context,
  String message, {
  TostyType type = TostyType.plain,
  Duration duration = const Duration(seconds: 3),
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  final Color background;
  switch (type) {
    case TostyType.success:
      background = const Color(0xFF27AE60);
    case TostyType.error:
      background = const Color(0xFFB00020);
    case TostyType.info:
    case TostyType.plain:
      background = AppTheme.drawerCard;
  }

  final entry = OverlayEntry(
    builder: (ctx) {
      return Positioned(
        bottom: 24,
        left: 20,
        right: 20,
        child: Material(
          color: Colors.transparent,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 8,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: DefaultTextStyle(
                style: const TextStyle(
                  color: AppTheme.cardWhite,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                child: Text(message, textAlign: TextAlign.center),
              ),
            ),
          ),
        ),
      );
    },
  );

  overlay.insert(entry);
  Timer(duration, () {
    if (entry.mounted) {
      entry.remove();
    }
  });
}

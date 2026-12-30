import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum AppToastType { success, error, info, plain }

class AppToast {
  static OverlayEntry? _activeEntry;
  static bool _activeEntryInserted = false;

  static void dismiss() {
    final entry = _activeEntry;
    final wasInserted = _activeEntryInserted;
    _activeEntry = null;
    _activeEntryInserted = false;
    if (entry != null && wasInserted) {
      try {
        entry.remove();
      } catch (_) {}
    }
  }

  static void show(
    BuildContext context,
    String message, {
    AppToastType type = AppToastType.plain,
    Duration duration = const Duration(seconds: 3),
  }) {
    ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
    dismiss();

    final overlay =
        Overlay.maybeOf(context, rootOverlay: true) ??
        Navigator.maybeOf(context, rootNavigator: true)?.overlay;
    if (overlay == null) return;

    final Color background;
    final IconData leadingIcon;
    switch (type) {
      case AppToastType.success:
        background = const Color(0xFF1F8B4C);
        leadingIcon = Icons.check_circle_outline_rounded;
      case AppToastType.error:
        background = const Color(0xFFB00020);
        leadingIcon = Icons.error_outline_rounded;
      case AppToastType.info:
      case AppToastType.plain:
        background = AppTheme.drawerCard;
        leadingIcon = Icons.waves_rounded;
    }

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _ToastOverlayHost(
        duration: duration,
        onExpired: () {
          if (_activeEntry == entry) {
            dismiss();
          } else {
            try {
              entry.remove();
            } catch (_) {}
          }
        },
        background: background,
        leadingIcon: leadingIcon,
        message: message,
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);
    _activeEntryInserted = true;
  }
}

class _ToastOverlayHost extends StatefulWidget {
  final Duration duration;
  final VoidCallback onExpired;
  final Color background;
  final IconData leadingIcon;
  final String message;

  const _ToastOverlayHost({
    required this.duration,
    required this.onExpired,
    required this.background,
    required this.leadingIcon,
    required this.message,
  });

  @override
  State<_ToastOverlayHost> createState() => _ToastOverlayHostState();
}

class _ToastOverlayHostState extends State<_ToastOverlayHost> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, widget.onExpired);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Positioned(
      bottom: 24 + bottomInset,
      left: 18,
      right: 18,
      child: IgnorePointer(
        ignoring: true,
        child: SafeArea(
          top: false,
          child: Material(
            color: Colors.transparent,
            child: Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  color: widget.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black38,
                      blurRadius: 14,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(widget.leadingIcon, color: Colors.white, size: 19),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        widget.message,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppTheme.cardWhite,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

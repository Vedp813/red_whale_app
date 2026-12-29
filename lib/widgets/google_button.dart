import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'vector_whale_art.dart';

/// Font-scale-safe (`1.0x–2.0x`) accessible authentication button.
/// Uses `ConstrainedBox(minHeight: 54)` + `Flexible(Text)` so `"Continue with Google"`
/// never slices letters horizontally at `1.55x–2.0x` system font scales!
class AccessibleAuthButton extends StatelessWidget {
  final String label;
  final Widget leadingIcon;
  final bool isLoading;
  final VoidCallback? onPressed;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color borderColor;

  const AccessibleAuthButton({
    super.key,
    required this.label,
    required this.leadingIcon,
    this.isLoading = false,
    required this.onPressed,
    this.backgroundColor = Colors.white,
    this.foregroundColor = Colors.black87,
    this.borderColor = AppTheme.oceanDeep,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: !isLoading && onPressed != null,
      label: label,
      child: ConstrainedBox(
        // NEVER use fixed height: 52 — minHeight expands vertically at 1.55x-2.0x font scale!
        constraints: const BoxConstraints(
          minHeight: 54,
          minWidth: double.infinity,
        ),
        child: OutlinedButton(
          onPressed: isLoading ? null : onPressed,
          style: OutlinedButton.styleFrom(
            backgroundColor: backgroundColor,
            foregroundColor: foregroundColor,
            disabledBackgroundColor: backgroundColor.withValues(alpha: 0.72),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            side: BorderSide(color: borderColor, width: 1.8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: isLoading
              ? SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: foregroundColor,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    leadingIcon,
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: foregroundColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 15.5,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class GoogleButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool isLoading;
  final String label;

  const GoogleButton({
    super.key,
    this.onPressed,
    this.isLoading = false,
    this.label = 'Continue with Google',
  });

  @override
  Widget build(BuildContext context) {
    return AccessibleAuthButton(
      label: label,
      leadingIcon: const GoogleGLogoVector(size: 22),
      isLoading: isLoading,
      onPressed: onPressed,
    );
  }
}

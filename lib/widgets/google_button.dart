import 'package:flutter/material.dart';

/// A compact Google sign-in button component.
class GoogleButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const GoogleButton({super.key, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).primaryColor;
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Padding(
          padding: const EdgeInsets.only(right: 8.0),
          child: SizedBox(
            width: 28,
            height: 28,
            child: _assetOrIcon('assets/google.png'),
          ),
        ),
        label: const Text(
          'Continue with Google',
          style: TextStyle(fontSize: 16, color: Colors.black87),
        ),
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.all(Colors.white),
          side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.pressed)) {
              return BorderSide(
                color: primary.withValues(alpha: 0.7),
                width: 2.0,
              );
            }
            return BorderSide(color: primary, width: 2.0);
          }),
          overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.pressed)) {
              return primary.withValues(alpha: 0.08);
            }
            return null;
          }),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
          ),
        ),
      ),
    );
  }

  Widget _assetOrIcon(String path) {
    return Image.asset(
      path,
      width: 36,
      height: 36,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) =>
          Icon(Icons.image_not_supported, color: Colors.grey.shade700),
    );
  }
}

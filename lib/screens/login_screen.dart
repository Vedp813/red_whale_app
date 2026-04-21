import 'package:flutter/material.dart';
import '../widgets/google_button.dart';
import '../services/google_auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/tosty.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _loading = false;

  Future<void> _onGoogle() async {
    setState(() => _loading = true);
    final success = await GoogleAuthService.signInWithGoogle(context);
    if (!mounted) return;
    setState(() => _loading = false);
    if (success) {
      if (context.mounted) {
        showTosty(context, 'Login successful', type: TostyType.success);
      }
      // Replace the login screen with the home screen
      if (context.mounted) {
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
      }
    } else {
      if (context.mounted) {
        showTosty(context, 'Sign-in failed', type: TostyType.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.oceanDeep,
      body: SafeArea(
        child: Stack(
          children: [
            // background: match AppTheme primary background
            Container(color: AppTheme.oceanDeep),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 24.0, horizontal: 16.0),
                child: Column(
                  children: [
                    Center(
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 420),
                        padding: const EdgeInsets.all(22.0),
                        decoration: BoxDecoration(
                          color: AppTheme.cardWhite,
                          borderRadius: BorderRadius.circular(22.0),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.25), blurRadius: 18, offset: const Offset(0, 6))],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // logo (falls back to icon if asset missing)
                            SizedBox(
                              height: 72,
                              child: Image.asset(
                                'assets/logo.png',
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) => CircleAvatar(radius: 36, backgroundColor: Colors.white12, child: Icon(Icons.pets, size: 40, color: Theme.of(context).colorScheme.primary)),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text('Red Whale', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: const Color(0xFFCF1836))),
                            const SizedBox(height: 20),
                            // Google button component
                            GoogleButton(onPressed: _onGoogle),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_loading) const CircularProgressIndicator(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

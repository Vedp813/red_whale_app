import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../provider/auth_provider_signin.dart';
import '../services/api_service.dart';
import '../services/connectivity_helper.dart';
import '../theme/app_theme.dart';
import 'app_toast.dart';

Future<bool> showEmailAuthSheet(
  BuildContext context, {
  bool initialRegisterMode = false,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _EmailAuthModal(initialRegisterMode: initialRegisterMode),
  );
  return result == true;
}

class _EmailAuthModal extends StatefulWidget {
  final bool initialRegisterMode;
  const _EmailAuthModal({required this.initialRegisterMode});

  @override
  State<_EmailAuthModal> createState() => _EmailAuthModalState();
}

class _EmailAuthModalState extends State<_EmailAuthModal> {
  static final RegExp _emailRegex = RegExp(
    r'^[^@\s]+@[^@\s.]+\.[^@\s]{2,}$',
  );

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  late bool _isRegister;
  bool _submitting = false;
  bool _obscurePassword = true;
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    _isRegister = widget.initialRegisterMode;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    final name = _nameCtrl.text.trim();

    if (!_emailRegex.hasMatch(email)) {
      setState(() => _inlineError = 'Please enter a valid email address.');
      return;
    }
    if (_isRegister && password.length < 8) {
      setState(
        () => _inlineError = 'Password must be at least 8 characters long.',
      );
      return;
    }
    if (password.isEmpty) {
      setState(() => _inlineError = 'Please enter your password.');
      return;
    }

    setState(() {
      _inlineError = null;
      _submitting = true;
    });

    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
    final online = await ConnectivityHelper.hasInternetConnection();
    if (!online) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _inlineError =
            "You're offline right now — continue as Guest and sync your streak later!";
      });
      return;
    }

    final guestMerge = auth.buildPendingGuestMergePayload();

    try {
      final res = _isRegister
          ? await ApiService.registerWithEmail(
              email: email,
              password: password,
              displayName: name.isEmpty ? null : name,
              guestMerge: guestMerge,
            )
          : await ApiService.loginWithEmail(
              email: email,
              password: password,
              guestMerge: guestMerge,
            );

      await auth.applyAuthenticatedUser(
        idToken: res.token,
        providerKind: 'email',
        userInfo: res.user,
        fallbackDisplayName: name.isEmpty ? email.split('@').first : name,
      );

      if (!mounted) return;
      Navigator.of(context).pop(true);
      AppToast.show(
        context,
        guestMerge != null
            ? 'Account saved! Your streak & Fish Coin are synced forever.'
            : 'Welcome back to Red Whale!',
        type: AppToastType.success,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _inlineError = e.userMessage;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _inlineError =
            'Could not connect to Red Whale server. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final bool ultraCompact = (screenHeight - bottomInset) < 280;
    final auth = Provider.of<AuthProviderSignIn>(context, listen: false);
    final hasGuestProgress = auth.isGuest && (auth.credits > 0 || auth.streak > 0);

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        margin: ultraCompact
            ? const EdgeInsets.symmetric(horizontal: 10, vertical: 2)
            : const EdgeInsets.fromLTRB(12, 24, 12, 16),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppTheme.drawerBg,
          borderRadius: BorderRadius.circular(ultraCompact ? 20 : 28),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: SingleChildScrollView(
          padding: ultraCompact
              ? const EdgeInsets.fromLTRB(18, 10, 18, 14)
              : const EdgeInsets.fromLTRB(22, 18, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _isRegister ? 'Create Email Account' : 'Sign In with Email',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                hasGuestProgress
                    ? 'Your ${auth.streak}-day streak & ${auth.credits} Fish Coin will merge automatically!'
                    : 'Sync your daily waves, streaks & sanctuary across devices.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              if (_isRegister) ...[
                _buildField(
                  controller: _nameCtrl,
                  label: 'First Name (optional)',
                  icon: Icons.person_outline_rounded,
                  keyboardType: TextInputType.name,
                ),
                const SizedBox(height: 12),
              ],
              _buildField(
                controller: _emailCtrl,
                label: 'Email address',
                icon: Icons.alternate_email_rounded,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 12),
              _buildField(
                controller: _passwordCtrl,
                label: _isRegister ? 'Password (8+ characters)' : 'Password',
                icon: Icons.lock_outline_rounded,
                obscureText: _obscurePassword,
                suffix: IconButton(
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: AppTheme.textMuted,
                    size: 20,
                  ),
                ),
              ),
              if (_inlineError != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: AppTheme.whaleCrimson.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.whaleLight.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    _inlineError!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: 54,
                  minWidth: double.infinity,
                ),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.whaleCrimson,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _isRegister
                              ? 'Create Account & Sync'
                              : 'Sign In & Sync',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: _submitting
                    ? null
                    : () => setState(() {
                        _isRegister = !_isRegister;
                        _inlineError = null;
                      }),
                child: Text(
                  _isRegister
                      ? 'Already have an account? Sign In'
                      : 'New here? Create an Email Account',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscureText = false,
    Widget? suffix,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      enabled: !_submitting,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: AppTheme.textMuted, fontSize: 13.5),
        prefixIcon: Icon(icon, color: AppTheme.textMuted, size: 20),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.black.withValues(alpha: 0.20),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppTheme.whaleLight, width: 1.5),
        ),
      ),
    );
  }
}

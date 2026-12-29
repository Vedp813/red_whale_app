import 'dart:io' show Platform;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/user_model.dart';
import '../provider/auth_provider_signin.dart';
import '../widgets/app_toast.dart';
import 'api_service.dart';
import 'connectivity_helper.dart';

class GoogleAuthService {
  static bool _initialized = false;

  static Future<void> _ensureInitialized() async {
    if (_initialized) return;
    final isApple = !kIsWeb && (Platform.isIOS || Platform.isMacOS);
    await GoogleSignIn.instance.initialize(
      clientId: isApple ? googleIosClientId : null,
      serverClientId: googleWebClientId,
    );
    _initialized = true;
  }

  static Future<bool> signInWithGoogle(BuildContext context) async {
    final authProvider = Provider.of<AuthProviderSignIn>(
      context,
      listen: false,
    );

    // Check connectivity BEFORE invoking GMS so offline taps never trigger white ErrorActivity
    // or a misleading "Sign-in cancelled" toast.
    final online = await ConnectivityHelper.hasInternetConnection();
    if (!online) {
      if (context.mounted) {
        AppToast.show(
          context,
          "You're offline — try Today's Quest offline as Guest!",
          type: AppToastType.info,
        );
      }
      return false;
    }

    final ready = await authProvider.ensureFirebaseReady();
    if (!ready) {
      if (context.mounted) {
        AppToast.show(
          context,
          'Google sign-in is unavailable on this device. Try Email or Guest mode!',
          type: AppToastType.info,
        );
      }
      return false;
    }

    final googleSignIn = GoogleSignIn.instance;

    try {
      await _ensureInitialized();
      final GoogleSignInAccount googleUser = await googleSignIn.authenticate(
        scopeHint: const ['email'],
      );

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final String? googleIdToken = googleAuth.idToken;
      if (googleIdToken == null || googleIdToken.isEmpty) {
        if (context.mounted) {
          AppToast.show(
            context,
            'Could not complete Google sign-in. Please try Email or Guest mode.',
            type: AppToastType.error,
          );
        }
        await googleSignIn.signOut();
        return false;
      }

      final credential = GoogleAuthProvider.credential(idToken: googleIdToken);
      final userCredential = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );
      final firebaseIdToken = await userCredential.user?.getIdToken();

      if (firebaseIdToken == null || firebaseIdToken.isEmpty) {
        if (context.mounted) {
          AppToast.show(
            context,
            'Could not verify sign-in session. Please try again.',
            type: AppToastType.error,
          );
        }
        await googleSignIn.signOut();
        return false;
      }

      try {
        final guestMerge = authProvider.buildPendingGuestMergePayload();
        final UserModel userInfo = await ApiService.fetchLoginInfo(
          firebaseIdToken,
          guestMerge: guestMerge,
        );

        await authProvider.applyAuthenticatedUser(
          idToken: firebaseIdToken,
          providerKind: 'google',
          userInfo: userInfo,
          fallbackDisplayName:
              userCredential.user?.displayName ?? userInfo.email ?? 'Explorer',
          photoUrl: userCredential.user?.photoURL ?? '',
        );
        return true;
      } catch (e) {
        await googleSignIn.signOut();
        await FirebaseAuth.instance.signOut();
        if (context.mounted) {
          final msg = e is ApiException
              ? e.userMessage
              : 'Could not reach Red Whale server. Try Guest mode while offline!';
          AppToast.show(context, msg, type: AppToastType.error);
        }
        return false;
      }
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        final stillOnline = await ConnectivityHelper.hasInternetConnection(
          timeout: const Duration(milliseconds: 900),
        );
        if (context.mounted) {
          AppToast.show(
            context,
            stillOnline
                ? 'Sign-in cancelled'
                : "You're offline — try Today's Quest offline as Guest!",
            type: AppToastType.info,
          );
        }
        return false;
      }
      if (context.mounted) {
        AppToast.show(
          context,
          'Google sign-in unavailable right now. You can dive in as Guest or use Email.',
          type: AppToastType.error,
        );
      }
      return false;
    } on FirebaseAuthException {
      try {
        await googleSignIn.signOut();
      } catch (_) {}
      if (context.mounted) {
        AppToast.show(
          context,
          'Could not verify Google account. Try Email or Guest mode.',
          type: AppToastType.error,
        );
      }
      return false;
    } catch (_) {
      try {
        await googleSignIn.signOut();
      } catch (_) {}
      if (context.mounted) {
        AppToast.show(
          context,
          'Sign-in interrupted. Please check your connection or dive in as Guest.',
          type: AppToastType.error,
        );
      }
      return false;
    }
  }
}

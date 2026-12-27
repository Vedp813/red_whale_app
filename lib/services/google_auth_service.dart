import 'dart:io' show Platform;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/user_model.dart';
import '../provider/auth_provider_signin.dart';
import '../widgets/tosty.dart';
import 'api_service.dart';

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
    final googleSignIn = GoogleSignIn.instance;
    final authProvider = Provider.of<AuthProviderSignIn>(context, listen: false);

    try {
      await _ensureInitialized();
      final GoogleSignInAccount googleUser = await googleSignIn.authenticate(
        scopeHint: const ['email'],
      );

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final String? googleIdToken = googleAuth.idToken;
      if (googleIdToken == null || googleIdToken.isEmpty) {
        if (kDebugMode) {
          debugPrint('GoogleSignIn returned no idToken');
        }
        if (context.mounted) {
          showTosty(
            context,
            'Google sign-in returned no ID token. Check Firebase SHA-1 setup.',
            type: TostyType.error,
          );
        }
        await googleSignIn.signOut();
        return false;
      }

      final credential = GoogleAuthProvider.credential(idToken: googleIdToken);
      final userCredential =
          await FirebaseAuth.instance.signInWithCredential(credential);
      final firebaseIdToken = await userCredential.user?.getIdToken();

      if (firebaseIdToken == null || firebaseIdToken.isEmpty) {
        if (context.mounted) {
          showTosty(
            context,
            'Failed to obtain Firebase ID token.',
            type: TostyType.error,
          );
        }
        await googleSignIn.signOut();
        return false;
      }

      try {
        final UserModel userInfo =
            await ApiService.fetchLoginInfo(firebaseIdToken);

        authProvider.setUser(
          idToken: firebaseIdToken,
          email: userInfo.email ?? userCredential.user?.email ?? '',
          displayName:
              userCredential.user?.displayName ?? userInfo.email ?? 'Explorer',
          photoUrl: userCredential.user?.photoURL ?? '',
          credits: userInfo.fishCoins,
          streak: userInfo.streak,
          maxStreak: userInfo.maxStreak,
          curTaskId: userInfo.curTaskId,
          curTaskStatus: userInfo.curTaskStatus,
        );
        return true;
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Backend login failed: $e');
        }
        // Keep Firebase session cleared if server login failed so user can retry cleanly
        await googleSignIn.signOut();
        await FirebaseAuth.instance.signOut();
        if (context.mounted) {
          showTosty(
            context,
            'Could not connect to server: $e',
            type: TostyType.error,
          );
        }
        return false;
      }
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        if (context.mounted) {
          showTosty(context, 'Sign-in cancelled', type: TostyType.info);
        }
        return false;
      }
      if (kDebugMode) {
        debugPrint('GoogleSignInException: ${e.code} - ${e.description}');
      }
      if (context.mounted) {
        showTosty(
          context,
          'Google sign-in error (${e.code.name}). Verify SHA-1 in Firebase.',
          type: TostyType.error,
        );
      }
      return false;
    } on FirebaseAuthException catch (e) {
      try {
        await googleSignIn.signOut();
      } catch (_) {}
      if (context.mounted) {
        showTosty(
          context,
          'Authentication error: ${e.code}',
          type: TostyType.error,
        );
      }
      return false;
    } catch (e) {
      try {
        await googleSignIn.signOut();
      } catch (_) {}
      if (kDebugMode) {
        debugPrint('GoogleAuthService.signInWithGoogle error: $e');
      }
      if (context.mounted) {
        showTosty(context, 'Sign-in failed: $e', type: TostyType.error);
      }
      return false;
    }
  }
}

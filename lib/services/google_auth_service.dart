import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../provider/auth_provider_signin.dart';
import '../config.dart';
import 'api_service.dart';
import '../models/user_model.dart';

class GoogleAuthService {
  static Future<bool> signInWithGoogle(BuildContext context) async {
    final googleSignIn = GoogleSignIn.instance;
    final authProvider = Provider.of<AuthProviderSignIn>(context, listen: false);

    try {
      await googleSignIn.initialize();
      final GoogleSignInAccount? googleUser = await googleSignIn.authenticate();
      if (googleUser == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Google sign-in cancelled')));
        }
        return false;
      }

      final googleAuth = await googleUser.authentication;
      final googleIdToken = googleAuth.idToken;
      if (googleIdToken == null) {
        print('GoogleSignIn returned no idToken');
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Google sign-in returned no ID token')));
        }
        await googleSignIn.signOut();
        return false;
      }

      try {
        final credential = GoogleAuthProvider.credential(
          idToken: googleIdToken,
        );

        final userCredential = await FirebaseAuth.instance.signInWithCredential(credential);
        final firebaseIdToken = await userCredential.user?.getIdToken();
        if (firebaseIdToken == null) {
          // ignore: avoid_print
          print('Failed to obtain Firebase ID token after sign-in');
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to obtain Firebase ID token')));
          }
          await googleSignIn.signOut();
          return false;
        }

        try {
          final UserModel userInfo = await ApiService.fetchLoginInfo(firebaseIdToken);

          authProvider.setUser(
            idToken: firebaseIdToken,
            email: userInfo.email ?? userCredential.user?.email ?? '',
            displayName: userCredential.user?.displayName ?? userInfo.email ?? '',
            photoUrl: userCredential.user?.photoURL ?? '',
            credits: userInfo.fishCoins,
            streak: userInfo.streak,
            maxStreak: userInfo.maxStreak,
          );

        } catch (e) {
          // ignore: avoid_print
          print('Backend login failed: $e');
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Server login failed: $e')));
          }
          await googleSignIn.signOut();
          return false;
        }

        return true;
      } on FirebaseAuthException catch (e) {
        // Firebase likely not initialized or other auth error
        // ignore: avoid_print
        print('Firebase sign-in error: $e');
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Firebase sign-in error: ${e.code}')));
        }
        await googleSignIn.signOut();
        return false;
      }
    } catch (e) {
      try {
        await googleSignIn.signOut();
      } catch (_) {}
      // Log and show final catch-all error
      // ignore: avoid_print
      print('GoogleAuthService.signInWithGoogle error: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sign-in failed: $e')));
      }
      return false;
    }
  }
}

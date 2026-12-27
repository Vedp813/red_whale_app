import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'provider/auth_provider_signin.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'theme.dart';
import 'theme/app_theme.dart';

Future<bool> _initFirebaseSafely() async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    return true;
  } catch (e, st) {
    if (kDebugMode) {
      debugPrint('Firebase.initializeApp() error: $e\n$st');
    }
    try {
      if (!kIsWeb && (Platform.isIOS || Platform.isMacOS)) {
        await Firebase.initializeApp(
          options: const FirebaseOptions(
            apiKey: 'AIzaSyCcRSR22yeR2SmIjD4_Tym0HwPZEQglRF4',
            appId: '1:595215367350:ios:db0ec32ab63ed2badcfa17',
            messagingSenderId: '595215367350',
            projectId: 'redwhale-backend',
            storageBucket: 'redwhale-backend.firebasestorage.app',
            iosClientId:
                '595215367350-sao895m18ugt8baug0860kibf0fv2f61.apps.googleusercontent.com',
            iosBundleId: 'com.redwhale.app',
          ),
        );
        return true;
      }
    } catch (e2) {
      if (kDebugMode) {
        debugPrint('Fallback Firebase.initializeApp() failed: $e2');
      }
    }
    return false;
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final firebaseReady = await _initFirebaseSafely();

  final authProvider = AuthProviderSignIn();
  if (firebaseReady) {
    authProvider.bindFirebaseAuth();
  }

  runApp(
    ChangeNotifierProvider<AuthProviderSignIn>.value(
      value: authProvider,
      child: MyApp(firebaseReady: firebaseReady),
    ),
  );
}

class MyApp extends StatefulWidget {
  final bool firebaseReady;

  const MyApp({super.key, this.firebaseReady = true});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late bool _firebaseReady;
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    _firebaseReady = widget.firebaseReady;
  }

  Future<void> _retryInit() async {
    setState(() => _retrying = true);
    final ok = await _initFirebaseSafely();
    if (!mounted) return;
    if (ok) {
      Provider.of<AuthProviderSignIn>(context, listen: false)
          .bindFirebaseAuth();
    }
    setState(() {
      _firebaseReady = ok;
      _retrying = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Red Whale',
      theme: appTheme,
      home: !_firebaseReady
          ? _ConnectionUnavailableScreen(
              retrying: _retrying,
              onRetry: _retryInit,
            )
          : Consumer<AuthProviderSignIn>(
              builder: (context, auth, _) {
                if (auth.isInitializing) {
                  return const Scaffold(
                    backgroundColor: AppTheme.oceanDeep,
                    body: Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  );
                }
                if (auth.isAuthenticated) {
                  return const HomeScreen();
                }
                return const LoginScreen();
              },
            ),
    );
  }
}

class _ConnectionUnavailableScreen extends StatelessWidget {
  final bool retrying;
  final VoidCallback onRetry;

  const _ConnectionUnavailableScreen({
    required this.retrying,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.oceanDeep,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/logo.png',
                  height: 84,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.cloud_off_rounded,
                    size: 64,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Could not start Red Whale',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Please check your internet connection and try again.',
                  style: TextStyle(color: AppTheme.textMuted, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.whaleCrimson,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 14,
                    ),
                  ),
                  onPressed: retrying ? null : onRetry,
                  child: retrying
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Try Again'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

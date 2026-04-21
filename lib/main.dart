import 'package:flutter/material.dart';
import 'screens/login_screen.dart';
import 'theme.dart';
import 'package:firebase_core/firebase_core.dart';
import 'dart:io' show Platform;
import 'package:provider/provider.dart';
import 'provider/auth_provider_signin.dart';
String? _firebaseInitError;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
  } catch (e, st) {

    print('Firebase.initializeApp() error: $e');
    print(st);
    // Try a fallback initialization with explicit options (useful when
    // GoogleService-Info.plist isn't picked up at runtime).
    try {
      if (Platform.isIOS || Platform.isMacOS) {
        await Firebase.initializeApp(
          options: const FirebaseOptions(
            apiKey: 'AIzaSyCcRSR22yeR2SmIjD4_Tym0HwPZEQglRF4',
            appId: '1:595215367350:ios:db0ec32ab63ed2badcfa17',
            messagingSenderId: '595215367350',
            projectId: 'redwhale-backend',
            storageBucket: 'redwhale-backend.firebasestorage.app',
          ),
        );
        _firebaseInitError = null;
      } else {
        _firebaseInitError = '$e\n$st';
      }
    } catch (e2, st2) {
      print('Fallback Firebase.initializeApp() failed: $e2');
      print(st2);
      _firebaseInitError = '$e\n$st\nFALLBACK: $e2\n$st2';
    }
  }

  runApp(
    ChangeNotifierProvider(
      create: (_) => AuthProviderSignIn(),
      child: MyApp(firebaseInitError: _firebaseInitError),
    ),
  );
}

class MyApp extends StatelessWidget {
  final String? firebaseInitError;

  const MyApp({super.key, this.firebaseInitError});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Red Whale',
      theme: appTheme,
      home: firebaseInitError == null
          ? const LoginScreen()
          : Scaffold(
              appBar: AppBar(title: const Text('Initialization error')),
              body: Padding(
                padding: const EdgeInsets.all(16.0),
                            child: Builder(
                              builder: (innerCtx) => Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Firebase initialization failed.',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      child: Text(firebaseInitError ?? '', style: const TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () async {
                        try {
                          await Firebase.initializeApp();
                                    if (innerCtx.mounted) {
                            // ignore: avoid_print
                            print('Firebase re-initialized');
                          }
                        } catch (e) {
                          // ignore: avoid_print
                          print('Re-init failed: $e');
                        }
                      },
                      child: const Text('Retry initialize'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () {
                        // Useful troubleshooting steps for iOS
                        showDialog(
                                    context: innerCtx,
                          builder: (_) => AlertDialog(
                            title: const Text('Troubleshooting'),
                            content: const Text('For iOS: ensure GoogleService-Info.plist is in Runner target, run `pod install --repo-update` in ios/, then rebuild from Xcode.'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
                            ],
                          ),
                        );
                      },
                      child: const Text('Show troubleshooting steps'),
                    ),
                  ],
                ),
              ),
            ),
          )
    );
  }
}

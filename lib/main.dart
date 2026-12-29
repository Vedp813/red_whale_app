import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'provider/auth_provider_signin.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF062637),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Zero-Jank Startup: render Frame 1 immediately and warm up Firebase, cache & offline queue asynchronously!
  final authProvider = AuthProviderSignIn();
  runApp(
    ChangeNotifierProvider<AuthProviderSignIn>.value(
      value: authProvider,
      child: const RedWhaleApp(),
    ),
  );
  unawaited(authProvider.bootstrap());
}

class RedWhaleApp extends StatelessWidget {
  const RedWhaleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Red Whale',
      theme: AppTheme.themeData,
      home: Consumer<AuthProviderSignIn>(
        builder: (context, auth, _) {
          if (auth.hasActiveSession) {
            return const HomeScreen();
          }
          return const LoginScreen();
        },
      ),
    );
  }
}

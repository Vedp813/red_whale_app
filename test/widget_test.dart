import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:red_whale/main.dart';
import 'package:red_whale/provider/auth_provider_signin.dart';
import 'package:red_whale/screens/home_screen.dart';
import 'package:red_whale/screens/login_screen.dart';
import 'package:red_whale/screens/ocean_sanctuary_screen.dart';
import 'package:red_whale/services/media_compressor.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List _buildJpegWithGpsExif() {
  final b = BytesBuilder();
  b.add([0xFF, 0xD8]);
  const jfif = [
    0x4A, 0x46, 0x49, 0x46, 0x00, 0x01, 0x01, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00,
  ];
  b.add([0xFF, 0xE0, 0x00, jfif.length + 2, ...jfif]);
  final exifPayload = 'Exif\x00\x00GPS_LAT_37.7749_LNG_-122.4194'.codeUnits;
  b.add([0xFF, 0xE1, 0x00, exifPayload.length + 2, ...exifPayload]);
  final comPayload = 'Home address 123 Coral Reef Way'.codeUnits;
  b.add([0xFF, 0xFE, 0x00, comPayload.length + 2, ...comPayload]);
  b.add([0xFF, 0xDA, 0x00, 0x08, 0x01, 0x01, 0x00, 0x00, 0x3F, 0x00, 0xAA, 0xBB]);
  b.add([0xFF, 0xD9]);
  return b.takeBytes();
}

Widget _wrapWithMediaOverrides({
  required AuthProviderSignIn auth,
  required Widget home,
  Size size = const Size(411, 891),
  double fontScale = 1.0,
  bool disableAnimations = false,
}) {
  return ChangeNotifierProvider<AuthProviderSignIn>.value(
    value: auth,
    child: MaterialApp(
      builder: (context, child) {
        final base = MediaQuery.of(context);
        return MediaQuery(
          data: base.copyWith(
            size: size,
            textScaler: TextScaler.linear(fontScale),
            disableAnimations: disableAnimations,
          ),
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: child,
          ),
        );
      },
      home: home,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('MediaCompressor strips EXIF GPS & comments and rejects invalid magic bytes', () {
    final rawJpeg = _buildJpegWithGpsExif();
    final rawAscii = String.fromCharCodes(rawJpeg);
    expect(rawAscii, contains('GPS_LAT_37.7749'));
    expect(rawAscii, contains('123 Coral Reef Way'));

    final sanitized = MediaCompressor.stripExifAndValidateSync(rawJpeg);
    expect(sanitized.mimeType, 'image/jpeg');
    expect(sanitized.strippedMetadata, isTrue);

    final cleanAscii = String.fromCharCodes(sanitized.bytes);
    expect(cleanAscii, isNot(contains('GPS_LAT_37.7749')));
    expect(cleanAscii, isNot(contains('123 Coral Reef Way')));
    expect(sanitized.bytes.first, 0xFF);
    expect(sanitized.bytes[1], 0xD8);

    expect(
      () => MediaCompressor.stripExifAndValidateSync(
        Uint8List.fromList('not-an-image-payload-12345'.codeUnits),
      ),
      throwsA(isA<MediaCompressionException>()),
    );
  });

  testWidgets('0-FPS Idle CPU Discipline: LoginScreen & HomeScreen stop tickers after 1.2s settle',
      (WidgetTester tester) async {
    final auth = AuthProviderSignIn();
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProviderSignIn>.value(
        value: auth,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );

    // Start entrance ticker frame, advance past 1.2s settle, and verify 0 active animations!
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1400));
    expect(tester.hasRunningAnimations, isFalse);

    await auth.enterGuestMode();
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProviderSignIn>.value(
        value: auth,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1400));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('OS Reduced Motion disables animations immediately and exposes 1-tap Reveal Quest button',
      (WidgetTester tester) async {
    final auth = AuthProviderSignIn();
    await auth.enterGuestMode();

    await tester.pumpWidget(
      _wrapWithMediaOverrides(
        auth: auth,
        home: const HomeScreen(),
        disableAnimations: true,
      ),
    );
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.text("Reveal Today's Quest"), findsOneWidget);
  });

  testWidgets('1.55x Font Scale @ 480dpi, Landscape (2400x1080), and Split-Screen (1080x1350) have zero overflow',
      (WidgetTester tester) async {
    final auth = AuthProviderSignIn();

    // 1. 1.55x font scale at 480dpi logical width (360x800)
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrapWithMediaOverrides(
        auth: auth,
        home: const LoginScreen(),
        size: const Size(360, 800),
        fontScale: 1.55,
        disableAnimations: true,
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Dive In Now — No Account Needed'), findsOneWidget);

    // 2. Landscape (2400x1080 @ 3x = 800x360)
    tester.view.physicalSize = const Size(2400, 1080);
    await tester.pumpWidget(
      _wrapWithMediaOverrides(
        auth: auth,
        home: const LoginScreen(),
        size: const Size(800, 360),
        disableAnimations: true,
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Continue with Google'), findsOneWidget);

    // 3. Multi-window Split-Screen (1080x1350 @ 2.625x = 411x514)
    tester.view.physicalSize = const Size(1080, 1350);
    tester.view.devicePixelRatio = 2.625;
    await tester.pumpWidget(
      _wrapWithMediaOverrides(
        auth: auth,
        home: const LoginScreen(),
        size: const Size(411, 514),
        disableAnimations: true,
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Dive In Now — No Account Needed'), findsOneWidget);
  });

  testWidgets('End-to-End Guest Dive -> Gentle Wave Swap -> Complete -> Global Wave Pulse & Sanctuary',
      (WidgetTester tester) async {
    final auth = AuthProviderSignIn();
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProviderSignIn>.value(
        value: auth,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Consumer<AuthProviderSignIn>(
            builder: (_, a, _) =>
                a.hasActiveSession ? const HomeScreen() : const LoginScreen(),
          ),
        ),
      ),
    );
    await tester.pump();

    // Tap Guest-First CTA on LoginScreen
    await tester.tap(find.text('Dive In Now — No Account Needed'));
    await tester.pumpAndSettle();

    expect(auth.isGuest, isTrue);
    expect(find.text('Welcome, Explorer'), findsOneWidget);

    // Reveal Today's Quest via accessible 1-tap button
    await tester.tap(find.text("Reveal Today's Quest"));
    await tester.pumpAndSettle();

    // Open Gentle Wave Swap sheet and choose rainy weather swap
    final swapFinder = find.textContaining('Need a Gentle Wave?');
    expect(swapFinder, findsOneWidget);
    await tester.tap(swapFinder);
    await tester.pumpAndSettle();

    final rainyOption = find.text('Rainy or extreme weather');
    await tester.ensureVisible(rainyOption);
    await tester.tap(rainyOption);
    await tester.pumpAndSettle();
    expect(find.textContaining('GENTLE WAVE #'), findsOneWidget);

    // Complete Today's Wave as Guest
    final submitBtn = find.text('Complete Wave & Claim +1 Fish Coin');
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    expect(auth.credits, 1);
    expect(auth.streak, 1);
    expect(find.text('Save Your Streak & Fish Coin Forever'), findsOneWidget);
    expect(find.textContaining('mindful explorers rode today\'s wave'), findsOneWidget);

    // Verify Ocean Sanctuary screen renders cleanly & check RedWhaleApp root widget compiles
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProviderSignIn>.value(
        value: auth,
        child: MaterialApp(
          key: UniqueKey(),
          home: const OceanSanctuaryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ocean Sanctuary'), findsOneWidget);
    expect(find.text('Streak Buoy Shield'), findsOneWidget);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProviderSignIn>.value(
        value: auth,
        child: RedWhaleApp(key: UniqueKey()),
      ),
    );
    await tester.pump();
  });
}

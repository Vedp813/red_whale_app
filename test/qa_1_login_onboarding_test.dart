import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:red_whale/main.dart';
import 'package:red_whale/models/user_model.dart';
import 'package:red_whale/provider/auth_provider_signin.dart';
import 'package:red_whale/screens/home_screen.dart';
import 'package:red_whale/screens/login_screen.dart';
import 'package:red_whale/theme/app_theme.dart';
import 'package:red_whale/widgets/app_toast.dart';
import 'package:red_whale/widgets/google_button.dart';
import 'package:red_whale/widgets/vector_whale_art.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Full-app test harness matching [RedWhaleApp] routing (`LoginScreen` -> `HomeScreen`)
/// while applying [fontScale] and [disableAnimations] across all Navigator & Modal routes.
Widget _buildFullApp({
  required AuthProviderSignIn auth,
  double fontScale = 1.0,
  bool disableAnimations = false,
}) {
  return ChangeNotifierProvider<AuthProviderSignIn>.value(
    value: auth,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Red Whale',
      theme: AppTheme.themeData,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(fontScale),
            disableAnimations: disableAnimations,
          ),
          child: child!,
        );
      },
      home: Consumer<AuthProviderSignIn>(
        builder: (context, a, _) {
          if (a.hasActiveSession) {
            return const HomeScreen();
          }
          return const LoginScreen();
        },
      ),
    ),
  );
}

/// Isolated [LoginScreen] harness (used when isolating LoginScreen layout/hit-tests
/// from downstream [HomeScreen] rendering defects, while still verifying `auth.isGuest` transitions).
Widget _buildIsolatedLoginApp({
  required AuthProviderSignIn auth,
  double fontScale = 1.0,
  bool disableAnimations = false,
}) {
  return ChangeNotifierProvider<AuthProviderSignIn>.value(
    value: auth,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Red Whale',
      theme: AppTheme.themeData,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(fontScale),
            disableAnimations: disableAnimations,
          ),
          child: child!,
        );
      },
      home: const LoginScreen(),
    ),
  );
}

void _configureViewport(
  WidgetTester tester,
  Size logicalSize, {
  double bottomViewInset = 0.0,
}) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = logicalSize;
  tester.view.padding = FakeViewPadding.zero;
  tester.view.viewPadding = FakeViewPadding.zero;
  tester.view.viewInsets = FakeViewPadding(bottom: bottomViewInset);
  addTearDown(() {
    AppToast.dismiss();
    tester.view.reset();
  });
}

/// Scrolls [finder] into view, asserts its exact center pixel lies strictly inside
/// the visible unobstructed viewport (above any active soft keyboard inset),
/// and dispatches a real coordinate pointer tap via [WidgetTester.tapAt].
Future<Offset> _scrollAndTapCenterPixel(
  WidgetTester tester,
  Finder finder, {
  required Size viewport,
  double keyboardBottomInset = 0.0,
}) async {
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));

  final center = tester.getCenter(finder);
  final visibleMaxY = viewport.height - keyboardBottomInset;
  expect(
    center.dx,
    inInclusiveRange(0.0, viewport.width),
    reason:
        'Target center.dx ($center) must be inside viewport width ${viewport.width}',
  );
  expect(
    center.dy,
    inInclusiveRange(0.0, visibleMaxY),
    reason:
        'Target center.dy ($center) must be above keyboard / bottom edge (max visible Y: $visibleMaxY)',
  );

  await tester.tapAt(center);
  await tester.pump();
  return center;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppToast.dismiss();
  });

  group('1. Hero Red Whale Vector & Animation Coordinator Stress Tests', () {
    testWidgets(
      '1.1 Rapid 15x spam-tapping hero Red Whale via tapAt(getCenter) animates cleanly and settles to 0 FPS with zero exceptions',
      (WidgetTester tester) async {
        const viewport = Size(390, 844);
        _configureViewport(tester, viewport);
        final auth = AuthProviderSignIn();

        await tester.pumpWidget(_buildFullApp(auth: auth));
        await tester.pump(); // Start entrance animation
        expect(tester.takeException(), isNull);

        final whaleFinder = find.byType(RedWhaleVectorIllustration);
        expect(whaleFinder, findsOneWidget);

        // Rapid 15x spam-tap at exact rendered center pixel across varying micro-intervals
        for (int i = 0; i < 15; i++) {
          final center = tester.getCenter(whaleFinder);
          expect(center.dx, inInclusiveRange(0, viewport.width));
          expect(center.dy, inInclusiveRange(0, viewport.height));
          await tester.tapAt(center);
          if (i % 3 == 0) {
            await tester.pump();
          } else if (i % 3 == 1) {
            await tester.pump(const Duration(milliseconds: 16));
          } else {
            await tester.pump(const Duration(milliseconds: 45));
          }
          expect(tester.takeException(), isNull);
        }

        // Immediately after the 15th tap, bounce ticker must be running
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.hasRunningAnimations, isTrue);
        expect(tester.takeException(), isNull);

        // Advance past 1200ms bounce duration -> must settle strictly to 0 FPS!
        await tester.pump(const Duration(milliseconds: 1300));
        expect(tester.hasRunningAnimations, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '1.2 WhaleAnimationCoordinator respects OS Reduced Motion (0 FPS during 15x spam-tap) and stops ticker on AppLifecycleState.paused',
      (WidgetTester tester) async {
        const viewport = Size(390, 844);
        _configureViewport(tester, viewport);
        final auth = AuthProviderSignIn();

        // Part A: Reduced Motion (let Scrollbar initial 300ms thumb fade-in finish first)
        await tester.pumpWidget(
          _buildFullApp(auth: auth, disableAnimations: true),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.hasRunningAnimations, isFalse);

        final whaleFinder = find.byType(RedWhaleVectorIllustration);
        for (int i = 0; i < 15; i++) {
          await tester.tapAt(tester.getCenter(whaleFinder));
          await tester.pump(const Duration(milliseconds: 16));
          expect(tester.hasRunningAnimations, isFalse);
        }
        expect(tester.takeException(), isNull);

        // Part B: Normal motion interrupted mid-bounce by AppLifecycleState.paused
        await tester.pumpWidget(
          _buildFullApp(auth: auth, disableAnimations: false),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tapAt(tester.getCenter(whaleFinder));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.hasRunningAnimations, isTrue);

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        expect(tester.hasRunningAnimations, isFalse);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '1.3 Curve Physics Audit: WhaleAnimationCoordinator declares Curves.easeOutBack — must actually overshoot resting Y at t=0.75 instead of interpolating linearly',
      (WidgetTester tester) async {
        const viewport = Size(390, 844);
        _configureViewport(tester, viewport);
        final auth = AuthProviderSignIn();

        await tester.pumpWidget(_buildFullApp(auth: auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1400));

        final whaleFinder = find.byType(RedWhaleVectorIllustration);
        final restingCenter = tester.getCenter(whaleFinder);

        await tester.tapAt(restingCenter);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 900)); // t = 0.75
        final midBounceCenter = tester.getCenter(whaleFinder);

        await tester.pump(const Duration(milliseconds: 500));
        expect(
          midBounceCenter.dy < restingCenter.dy,
          isTrue,
          reason:
              'BUG in lib/widgets/vector_whale_art.dart:90-97: CurvedAnimation(curve: Curves.easeOutBack) '
              'is instantiated inside build() without dispose(), and builder ignores it by reading '
              '_controller.value linearly (got Y=${midBounceCenter.dy} instead of overshooting < ${restingCenter.dy})!',
        );
      },
    );
  });

  group('2. Feature Pills — Exact Center Pixel Tap, Barrier (20,20) Dismiss & Guest Transition', () {
    final pillSpecs = <Map<String, String>>[
      {
        'pill': 'Hold to Dive',
        'sheetTitle': 'Hold to Dive In',
        'headline': 'Tactile 1.4-second bioluminescent reveal',
      },
      {
        'pill': 'Daily Streaks',
        'sheetTitle': 'Compassionate Daily Streaks',
        'headline': 'Weather-proof Gentle Waves & Streak Buoy Shields',
      },
      {
        'pill': 'Fish Coins',
        'sheetTitle': 'Fish Coin Ocean Sanctuary',
        'headline': 'Earn +1 Fish Coin for every completed wave',
      },
    ];

    for (final spec in pillSpecs) {
      testWidgets(
        '2.1 Feature pill "${spec['pill']}" opens preview sheet by pixel tap, dismisses at barrier (20,20), and transitions to Guest session on standard 411x891 viewport',
        (WidgetTester tester) async {
          const viewport = Size(411, 891);
          _configureViewport(tester, viewport);
          final auth = AuthProviderSignIn();

          await tester.pumpWidget(_buildFullApp(auth: auth));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 1300));

          final pillFinder = find.text(spec['pill']!);
          await _scrollAndTapCenterPixel(tester, pillFinder, viewport: viewport);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          expect(find.text(spec['sheetTitle']!), findsOneWidget);
          expect(find.text(spec['headline']!), findsOneWidget);
          expect(
            find.text('Try It Right Now — No Account Needed'),
            findsOneWidget,
          );

          // Dismiss by tapping barrier pixel (20, 20) outside the sheet
          await tester.tapAt(const Offset(20, 20));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text(spec['sheetTitle']!), findsNothing);
          expect(auth.hasActiveSession, isFalse);

          // Re-open feature pill by pixel coordinate
          await _scrollAndTapCenterPixel(tester, pillFinder, viewport: viewport);
          await tester.pumpAndSettle();
          expect(find.text(spec['sheetTitle']!), findsOneWidget);

          // Tap "Try It Right Now — No Account Needed" by exact center pixel
          final ctaFinder = find.text('Try It Right Now — No Account Needed');
          await tester.tapAt(tester.getCenter(ctaFinder));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 1400));
          expect(tester.takeException(), isNull);

          expect(auth.isGuest, isTrue);
          expect(auth.hasActiveSession, isTrue);
          expect(find.byType(HomeScreen), findsOneWidget);
          expect(find.byType(LoginScreen), findsNothing);
        },
      );
    }

    testWidgets(
      '2.2 End-to-End Guest Transition on 390x844 (iPhone 14 width): tapping "Try It Right Now — No Account Needed" transitions to HomeScreen without RenderFlex overflow',
      (WidgetTester tester) async {
        const viewport = Size(390, 844);
        _configureViewport(tester, viewport);
        final auth = AuthProviderSignIn();

        await tester.pumpWidget(_buildFullApp(auth: auth));
        await tester.pump(const Duration(milliseconds: 1300));

        await _scrollAndTapCenterPixel(
          tester,
          find.text('Hold to Dive'),
          viewport: viewport,
        );
        await tester.pumpAndSettle();

        await tester.tapAt(
          tester.getCenter(find.text('Try It Right Now — No Account Needed')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1400));

        expect(auth.isGuest, isTrue);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason:
              'Transitioning from LoginScreen to HomeScreen on 390x844 overflowed HomeScreen status pill Row!',
        );
      },
    );

    testWidgets(
      '2.3 Adversarial: Feature Preview Sheet on 320x568 @ 2.0x font scale — barrier pixel (20, 20) must dismiss sheet and sheet text must not overflow',
      (WidgetTester tester) async {
        const viewport = Size(320, 568);
        _configureViewport(tester, viewport);
        final auth = AuthProviderSignIn();

        await tester.pumpWidget(
          _buildIsolatedLoginApp(auth: auth, fontScale: 2.0),
        );
        await tester.pump(const Duration(milliseconds: 1300));
        // Clear any initial LoginScreen pill overflow to test the modal sheet itself
        tester.takeException();

        await _scrollAndTapCenterPixel(
          tester,
          find.text('Daily Streaks'),
          viewport: viewport,
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Feature preview sheet itself overflowed at 320x568 @ 2.0x',
        );
        expect(find.text('Compassionate Daily Streaks'), findsOneWidget);

        // Attempt barrier dismissal at (20, 20)
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();
        expect(
          find.text('Compassionate Daily Streaks'),
          findsNothing,
          reason:
              'BUG in lib/screens/login_screen.dart:63: Feature preview sheet has margin.top=0, '
              'isScrollControlled=true, no maxHeight constraint, and no Close button — on 320x568 @ 2.0x '
              'the sheet covers (20, 20) so tapping (20, 20) cannot dismiss the modal!',
        );
      },
    );
  });

  group('3. Legal Document Sheets (Privacy Policy & Terms of Service) Pixel & Scroll Audit', () {
    final legalDocs = <Map<String, String>>[
      {
        'link': 'Privacy Policy',
        'snippet': 'Red Whale Privacy Promise (v2.0)',
        'bottomSnippet': 'Instant Account Deletion',
      },
      {
        'link': 'Terms of Service',
        'snippet': 'Red Whale Terms of Mindful Use (v2.0)',
        'bottomSnippet': 'Fair Play: Daily streaks and Fish Coins',
      },
    ];

    for (final doc in legalDocs) {
      testWidgets(
        '3.1 Legal link "${doc['link']}" opens by pixel tap, drag-scrolls content cleanly, closes via Close button AND barrier (20,20)',
        (WidgetTester tester) async {
          const viewport = Size(360, 640);
          _configureViewport(tester, viewport);
          final auth = AuthProviderSignIn();

          await tester.pumpWidget(_buildFullApp(auth: auth, fontScale: 1.55));
          await tester.pump(const Duration(milliseconds: 1300));
          expect(tester.takeException(), isNull);

          final linkFinder = find.text(doc['link']!);
          await _scrollAndTapCenterPixel(tester, linkFinder, viewport: viewport);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          expect(find.textContaining(doc['snippet']!), findsOneWidget);

          // Drag-scroll legal sheet content via real pointer coordinates
          final bodyTextFinder = find.textContaining(doc['snippet']!);
          final sheetScrollView = find.ancestor(
            of: bodyTextFinder,
            matching: find.byType(SingleChildScrollView),
          );
          final beforeScroll = tester
              .widget<SingleChildScrollView>(sheetScrollView)
              .controller;
          expect(beforeScroll, isNull); // Uses internal controller

          await tester.dragFrom(
            tester.getCenter(sheetScrollView),
            const Offset(0, -180),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.textContaining(doc['bottomSnippet']!), findsOneWidget);

          // Tap Close button by exact center pixel
          final closeFinder = find.text('Close');
          expect(closeFinder, findsOneWidget);
          await tester.tapAt(tester.getCenter(closeFinder));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.textContaining(doc['snippet']!), findsNothing);

          // Re-open and dismiss via barrier pixel (20, 20)
          await _scrollAndTapCenterPixel(tester, linkFinder, viewport: viewport);
          await tester.pumpAndSettle();
          expect(find.textContaining(doc['snippet']!), findsOneWidget);

          await tester.tapAt(const Offset(20, 20));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.textContaining(doc['snippet']!), findsNothing);
        },
      );
    }
  });

  group('4. Email Auth Sheet — Validation, Eye Toggle, Mode Switch & Keyboard @ 1.55x Stress', () {
    testWidgets(
      '4.1 Email Auth Sheet validates empty email, invalid email ("user@invalid"), short password ("1234567"), toggles eye obscureText, and switches Sign In <-> Create Account by pixel taps',
      (WidgetTester tester) async {
        const viewport = Size(390, 844);
        _configureViewport(tester, viewport);
        final auth = AuthProviderSignIn();

        await tester.pumpWidget(_buildFullApp(auth: auth));
        await tester.pump(const Duration(milliseconds: 1300));

        // Open Email Auth Sheet via pixel tap
        await _scrollAndTapCenterPixel(
          tester,
          find.text('Continue with Email'),
          viewport: viewport,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Sign In with Email'), findsOneWidget);

        // 1. Empty email submit
        await _scrollAndTapCenterPixel(
          tester,
          find.text('Sign In & Sync'),
          viewport: viewport,
        );
        await tester.pump();
        expect(
          find.text('Please enter a valid email address.'),
          findsOneWidget,
        );

        // 2. Invalid email ("user@invalid")
        final emailField = find.widgetWithText(TextField, 'Email address');
        await _scrollAndTapCenterPixel(tester, emailField, viewport: viewport);
        await tester.enterText(emailField, 'user@invalid');
        await tester.pump();

        await _scrollAndTapCenterPixel(
          tester,
          find.text('Sign In & Sync'),
          viewport: viewport,
        );
        await tester.pump();
        expect(
          find.text('Please enter a valid email address.'),
          findsOneWidget,
        );

        // 3. Valid email + empty password in Sign In mode
        await tester.enterText(emailField, 'explorer@redwhale.app');
        await tester.pump();
        await _scrollAndTapCenterPixel(
          tester,
          find.text('Sign In & Sync'),
          viewport: viewport,
        );
        await tester.pump();
        expect(find.text('Please enter your password.'), findsOneWidget);

        // 4. Toggle password visibility eye icon (obscureText true <-> false)
        Finder passwordFieldFinder() => find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.labelText?.startsWith('Password') ?? false),
        );

        expect(
          tester.widget<TextField>(passwordFieldFinder()).obscureText,
          isTrue,
        );
        final eyeOnFinder = find.byIcon(Icons.visibility_outlined);
        expect(eyeOnFinder, findsOneWidget);
        await tester.tapAt(tester.getCenter(eyeOnFinder));
        await tester.pump();

        expect(
          tester.widget<TextField>(passwordFieldFinder()).obscureText,
          isFalse,
        );
        final eyeOffFinder = find.byIcon(Icons.visibility_off_outlined);
        expect(eyeOffFinder, findsOneWidget);
        await tester.tapAt(tester.getCenter(eyeOffFinder));
        await tester.pump();

        expect(
          tester.widget<TextField>(passwordFieldFinder()).obscureText,
          isTrue,
        );

        // 5. Switch Sign In -> Create Account ("New here? Create an Email Account")
        await _scrollAndTapCenterPixel(
          tester,
          find.text('New here? Create an Email Account'),
          viewport: viewport,
        );
        await tester.pump();
        expect(find.text('Create Email Account'), findsOneWidget);
        expect(
          find.widgetWithText(TextField, 'First Name (optional)'),
          findsOneWidget,
        );
        expect(find.text('Please enter your password.'), findsNothing);

        // 6. Short password ("1234567" — 7 chars) in Create Account mode
        await _scrollAndTapCenterPixel(
          tester,
          passwordFieldFinder(),
          viewport: viewport,
        );
        await tester.enterText(passwordFieldFinder(), '1234567');
        await tester.pump();

        await _scrollAndTapCenterPixel(
          tester,
          find.text('Create Account & Sync'),
          viewport: viewport,
        );
        await tester.pump();
        expect(
          find.text('Password must be at least 8 characters long.'),
          findsOneWidget,
        );

        // 7. Switch Create Account -> Sign In ("Already have an account? Sign In")
        await _scrollAndTapCenterPixel(
          tester,
          find.text('Already have an account? Sign In'),
          viewport: viewport,
        );
        await tester.pump();
        expect(find.text('Sign In with Email'), findsOneWidget);
        expect(
          find.widgetWithText(TextField, 'First Name (optional)'),
          findsNothing,
        );
        expect(
          find.text('Password must be at least 8 characters long.'),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '4.2 Adversarial Email Validation: malformed emails ("first.last@invalid", "@.") must be rejected client-side before firing network auth',
      (WidgetTester tester) async {
        const viewport = Size(390, 844);
        _configureViewport(tester, viewport);
        final auth = AuthProviderSignIn();

        await tester.pumpWidget(_buildFullApp(auth: auth));
        await tester.pump(const Duration(milliseconds: 1300));

        await _scrollAndTapCenterPixel(
          tester,
          find.text('Continue with Email'),
          viewport: viewport,
        );
        await tester.pumpAndSettle();

        final emailField = find.widgetWithText(TextField, 'Email address');
        final passField = find.widgetWithText(TextField, 'Password');

        await tester.enterText(emailField, 'first.last@invalid');
        await tester.enterText(passField, 'ValidPass123!');
        await tester.pump();

        await _scrollAndTapCenterPixel(
          tester,
          find.text('Sign In & Sync'),
          viewport: viewport,
        );
        await tester.pump();

        final caughtClientSide = find
            .text('Please enter a valid email address.')
            .evaluate()
            .isNotEmpty;

        // Drain ConnectivityHelper lookup timeout timers if validation leaked through
        await tester.pump(const Duration(seconds: 5));

        expect(
          caughtClientSide,
          isTrue,
          reason:
              'BUG in lib/widgets/email_auth_sheet.dart:59: (!email.contains("@") || !email.contains(".")) '
              'accepted invalid email "first.last@invalid" (and "@.") and sent a network login request!',
        );
      },
    );

    testWidgets(
      '4.3 Email Auth Sheet with Keyboard Open (viewInsets.bottom: 320) at 1.55x font scale on 360x800: zero overflow & all fields/buttons scrollable + clickable strictly above keyboard (y < 480)',
      (WidgetTester tester) async {
        const viewport = Size(360, 800);
        _configureViewport(tester, viewport, bottomViewInset: 0);
        final auth = AuthProviderSignIn();

        await tester.pumpWidget(_buildFullApp(auth: auth, fontScale: 1.55));
        await tester.pump(const Duration(milliseconds: 1300));
        expect(tester.takeException(), isNull);

        await _scrollAndTapCenterPixel(
          tester,
          find.text('Continue with Email'),
          viewport: viewport,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Open 320px soft keyboard
        tester.view.viewInsets = const FakeViewPadding(bottom: 320);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Switch to Create Account while keyboard is open
        await _scrollAndTapCenterPixel(
          tester,
          find.text('New here? Create an Email Account'),
          viewport: viewport,
          keyboardBottomInset: 320,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Create Email Account'), findsOneWidget);

        final nameField = find.widgetWithText(
          TextField,
          'First Name (optional)',
        );
        await _scrollAndTapCenterPixel(
          tester,
          nameField,
          viewport: viewport,
          keyboardBottomInset: 320,
        );
        await tester.enterText(nameField, 'Maya');

        final emailField = find.widgetWithText(TextField, 'Email address');
        await _scrollAndTapCenterPixel(
          tester,
          emailField,
          viewport: viewport,
          keyboardBottomInset: 320,
        );
        await tester.enterText(emailField, 'user@invalid');

        final passField = find.widgetWithText(
          TextField,
          'Password (8+ characters)',
        );
        await _scrollAndTapCenterPixel(
          tester,
          passField,
          viewport: viewport,
          keyboardBottomInset: 320,
        );
        await tester.enterText(passField, '1234567');

        await _scrollAndTapCenterPixel(
          tester,
          find.byIcon(Icons.visibility_outlined),
          viewport: viewport,
          keyboardBottomInset: 320,
        );
        expect(tester.widget<TextField>(passField).obscureText, isFalse);

        await _scrollAndTapCenterPixel(
          tester,
          find.text('Create Account & Sync'),
          viewport: viewport,
          keyboardBottomInset: 320,
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(
          find.text('Please enter a valid email address.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '4.4 Adversarial Keyboard Open (viewInsets.bottom: 320) on compact split-screen 411x400: Email Auth Sheet fields must remain visible & clickable',
      (WidgetTester tester) async {
        const viewport = Size(411, 400);
        _configureViewport(tester, viewport, bottomViewInset: 0);
        final auth = AuthProviderSignIn();

        await tester.pumpWidget(_buildIsolatedLoginApp(auth: auth));
        await tester.pump(const Duration(milliseconds: 1300));
        tester.takeException(); // Ignore initial 411x400 pill overflow to isolate sheet keyboard test

        await _scrollAndTapCenterPixel(
          tester,
          find.text('Continue with Email'),
          viewport: viewport,
        );
        await tester.pumpAndSettle();

        // Raise 320px keyboard on 400px tall split-screen (leaving 80px vertical space, < 82px fixed margin+padding!)
        tester.view.viewInsets = const FakeViewPadding(bottom: 320);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Verify SingleChildScrollView inside EmailAuthModal still has positive readable height (>= 48px)
        final modalScroll = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(SingleChildScrollView),
        );
        final scrollSize = tester.getSize(modalScroll);
        expect(
          scrollSize.height,
          greaterThanOrEqualTo(48.0),
          reason:
              'BUG in lib/widgets/email_auth_sheet.dart:146-150: 82px of rigid outer margin+padding '
              'collapsed SingleChildScrollView height to ${scrollSize.height}px when keyboard (320px) opened on 411x400 split-screen, '
              'making all text fields & buttons 0px tall and completely untappable!',
        );
      },
    );
  });

  group('5. Extreme Viewports, Font Scales (1.55x & 2.0x), Google Auth & Hit-Test Matrix', () {
    final viewportMatrix = <Map<String, Object>>[
      {
        'name': '320x568 small phone @ 1.0x',
        'size': const Size(320, 568),
        'scale': 1.0,
      },
      {
        'name': '360x800 phone @ 1.55x',
        'size': const Size(360, 800),
        'scale': 1.55,
      },
      {
        'name': '360x800 phone @ 2.0x',
        'size': const Size(360, 800),
        'scale': 2.0,
      },
      {
        'name': '800x360 landscape @ 1.0x',
        'size': const Size(800, 360),
        'scale': 1.0,
      },
      {
        'name': '411x400 compact split-screen @ 1.0x',
        'size': const Size(411, 400),
        'scale': 1.0,
      },
    ];

    for (final cfg in viewportMatrix) {
      final name = cfg['name'] as String;
      final size = cfg['size'] as Size;
      final scale = cfg['scale'] as double;

      testWidgets(
        '5.1 Isolated LoginScreen Viewport Stress [$name]: zero overflow & every pill, legal link, auth button is scrollable + clickable by pixel coordinate',
        (WidgetTester tester) async {
          _configureViewport(tester, size);
          final auth = AuthProviderSignIn();

          await tester.pumpWidget(
            _buildIsolatedLoginApp(auth: auth, fontScale: scale),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 1300));
          expect(
            tester.takeException(),
            isNull,
            reason: 'LoginScreen threw layout/overflow exception on $name',
          );

          final guestBtnRect = tester.getRect(
            find.ancestor(
              of: find.text('Dive In Now — No Account Needed'),
              matching: find.byType(ElevatedButton),
            ),
          );
          final googleBtnRect = tester.getRect(find.byType(GoogleButton));
          expect(guestBtnRect.height, greaterThanOrEqualTo(54.0));
          expect(googleBtnRect.height, greaterThanOrEqualTo(54.0));
          expect(
            googleBtnRect.width,
            greaterThanOrEqualTo(200.0),
            reason:
                'On $name, GoogleButton width was crushed to ${googleBtnRect.width}px (< 200px)!',
          );

          // 1. Tap Whale center pixel
          await _scrollAndTapCenterPixel(
            tester,
            find.byType(RedWhaleVectorIllustration),
            viewport: size,
          );
          await tester.pump(const Duration(milliseconds: 1300));
          expect(tester.takeException(), isNull);

          // 2. Tap all 3 Feature Pills by center pixel -> close each sheet
          for (final pill in ['Hold to Dive', 'Daily Streaks', 'Fish Coins']) {
            await _scrollAndTapCenterPixel(
              tester,
              find.text(pill),
              viewport: size,
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            Navigator.of(
              tester.element(find.text('Try It Right Now — No Account Needed')),
            ).pop();
            await tester.pumpAndSettle();
          }

          // 3. Tap "Continue with Email" -> verify sheet opens cleanly -> pop
          await _scrollAndTapCenterPixel(
            tester,
            find.text('Continue with Email'),
            viewport: size,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Sign In with Email'), findsOneWidget);
          Navigator.of(tester.element(find.text('Sign In with Email'))).pop();
          await tester.pumpAndSettle();

          // 4. Tap "Privacy Policy" -> Close by pixel tap
          await _scrollAndTapCenterPixel(
            tester,
            find.text('Privacy Policy'),
            viewport: size,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tapAt(tester.getCenter(find.text('Close')));
          await tester.pumpAndSettle();

          // 5. Tap "Terms of Service" -> Close by pixel tap
          await _scrollAndTapCenterPixel(
            tester,
            find.text('Terms of Service'),
            viewport: size,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tapAt(tester.getCenter(find.text('Close')));
          await tester.pumpAndSettle();

          // 6. Tap "Dive In Now — No Account Needed" by pixel coordinate -> sets auth.isGuest = true
          await _scrollAndTapCenterPixel(
            tester,
            find.text('Dive In Now — No Account Needed'),
            viewport: size,
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(auth.isGuest, isTrue);
        },
      );
    }

    testWidgets(
      '5.2 Full-App Guest Dive Transition on 320x568 small phone: tapping "Dive In Now — No Account Needed" must render HomeScreen without catastrophic RenderFlex overflow',
      (WidgetTester tester) async {
        const size = Size(320, 568);
        _configureViewport(tester, size);
        final auth = AuthProviderSignIn();

        await tester.pumpWidget(_buildFullApp(auth: auth));
        await tester.pump(const Duration(milliseconds: 1300));
        expect(tester.takeException(), isNull);

        await _scrollAndTapCenterPixel(
          tester,
          find.text('Dive In Now — No Account Needed'),
          viewport: size,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1400));
        expect(
          tester.takeException(),
          isNull,
          reason:
              'BUG in lib/screens/home_screen.dart:340: constraints.maxHeight < 540 triggered 2-column landscape layout '
              'on portrait 320x568 phone, leaving 20px width for text column and causing 313px RenderFlex overflow!',
        );
      },
    );

    testWidgets(
      '5.3 GoogleButton pixel tap triggers loading guard (disables Guest/Google/Email buttons while in-flight) and AppToast cleans up 3s timer cleanly',
      (WidgetTester tester) async {
        const viewport = Size(390, 844);
        _configureViewport(tester, viewport);
        final auth = AuthProviderSignIn();

        await tester.pumpWidget(_buildFullApp(auth: auth));
        await tester.pump(const Duration(milliseconds: 1300));

        final googleFinder = find.byType(GoogleButton);
        await _scrollAndTapCenterPixel(tester, googleFinder, viewport: viewport);

        // Drain ConnectivityHelper lookup timeouts + AppToast 3s auto-dismiss timer
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(const Duration(seconds: 2));
        await tester.pump(const Duration(seconds: 4));
        expect(tester.takeException(), isNull);
        expect(auth.hasActiveSession, isFalse);
      },
    );

    testWidgets(
      '5.4 GoogleButton loading state blocks pixel taps & preserves >=54px height, and AppToast rapid 5x spam cleans up overlays without leaked timers',
      (WidgetTester tester) async {
        const viewport = Size(390, 844);
        _configureViewport(tester, viewport, bottomViewInset: 320);
        int tapCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.themeData,
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GoogleButton(
                        isLoading: true,
                        onPressed: () => tapCount++,
                      ),
                      ElevatedButton(
                        onPressed: () {
                          for (int i = 0; i < 5; i++) {
                            AppToast.show(
                              ctx,
                              'Toast #$i',
                              type: i.isEven
                                  ? AppToastType.info
                                  : AppToastType.error,
                            );
                          }
                        },
                        child: const Text('Spam Toast'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final googleFinder = find.byType(GoogleButton);
        expect(tester.getSize(googleFinder).height, greaterThanOrEqualTo(54.0));
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        await tester.tapAt(tester.getCenter(googleFinder));
        await tester.pump();
        expect(tapCount, 0);

        // Rapid 5x AppToast spam while keyboard inset (320px) is active
        await tester.tapAt(tester.getCenter(find.text('Spam Toast')));
        await tester.pump();
        expect(find.text('Toast #0'), findsNothing);
        expect(find.text('Toast #4'), findsOneWidget);
        // Toast must sit above the 320px keyboard (center.dy < 844 - 320 = 524)
        expect(
          tester.getCenter(find.text('Toast #4')).dy,
          lessThan(viewport.height - 320),
        );

        // Advance past 3s auto-expiry -> zero active toasts and zero leaked timers
        await tester.pump(const Duration(seconds: 4));
        expect(find.text('Toast #4'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '5.5 Authenticated Email session transition via applyAuthenticatedUser updates RedWhaleApp to HomeScreen and persists session on 411x891',
      (WidgetTester tester) async {
        const viewport = Size(411, 891);
        _configureViewport(tester, viewport);
        final auth = AuthProviderSignIn();

        await tester.pumpWidget(
          ChangeNotifierProvider<AuthProviderSignIn>.value(
            value: auth,
            child: const RedWhaleApp(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 1300));
        expect(find.byType(LoginScreen), findsOneWidget);

        await auth.applyAuthenticatedUser(
          idToken: 'jwt-test-token',
          providerKind: 'email',
          userInfo: const UserModel(
            uid: 'uid-maya-1',
            email: 'maya@redwhale.app',
            displayName: 'Maya',
            fishCoins: 3,
            streak: 4,
            maxStreak: 4,
            buoyShields: 1,
            curTaskId: 1,
            curTaskStatus: 'NOT_DONE',
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1400));
        expect(tester.takeException(), isNull);
        expect(auth.isAuthenticated, isTrue);
        expect(auth.isGuest, isFalse);
        expect(find.byType(HomeScreen), findsOneWidget);
      },
    );
  });
}

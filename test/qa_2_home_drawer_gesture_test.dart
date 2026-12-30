import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:red_whale/main.dart';
import 'package:red_whale/models/user_model.dart';
import 'package:red_whale/provider/auth_provider_signin.dart';
import 'package:red_whale/screens/home_screen.dart';
import 'package:red_whale/screens/login_screen.dart';
import 'package:red_whale/screens/my_tasks_screen.dart';
import 'package:red_whale/screens/ocean_sanctuary_screen.dart';
import 'package:red_whale/screens/task_screen.dart';
import 'package:red_whale/theme/app_theme.dart';
import 'package:red_whale/widgets/app_drawer.dart';
import 'package:red_whale/widgets/app_toast.dart';
import 'package:red_whale/widgets/header.dart';
import 'package:red_whale/widgets/vector_whale_art.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Full IOClient-compatible HTTP override for deterministic delete-account testing without touching lib/**
class _ConfigurableHttpOverrides extends HttpOverrides {
  final int statusCode;
  final Duration delay;
  final String responseBody;
  int deleteAccountCalls = 0;
  int deleteAccountCompletedResponses = 0;

  _ConfigurableHttpOverrides({
    required this.statusCode,
    this.delay = Duration.zero,
    this.responseBody = '{"status":"deleted"}',
  });

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _FakeHttpClient(this);
  }
}

class _FakeHttpClient implements HttpClient {
  final _ConfigurableHttpOverrides config;
  @override
  bool autoUncompress = true;
  @override
  Duration? connectionTimeout;
  @override
  Duration idleTimeout = const Duration(seconds: 15);
  @override
  int? maxConnectionsPerHost;
  @override
  String? userAgent;

  _FakeHttpClient(this.config);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    if (method.toUpperCase() == 'DELETE' && url.path.endsWith('/auth/account')) {
      config.deleteAccountCalls++;
    }
    return _FakeHttpClientRequest(config, method, url);
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  final _ConfigurableHttpOverrides config;
  @override
  final String method;
  @override
  final Uri uri;
  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  int contentLength = -1;
  @override
  bool persistentConnection = true;
  @override
  bool bufferOutput = true;
  @override
  Encoding encoding = utf8;

  final Completer<HttpClientResponse> _doneCompleter =
      Completer<HttpClientResponse>();

  _FakeHttpClientRequest(this.config, this.method, this.uri);

  @override
  Future<HttpClientResponse> get done => _doneCompleter.future;

  @override
  void add(List<int> data) {}

  @override
  void write(Object? object) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }

  @override
  Future<void> flush() async {}

  @override
  Future<HttpClientResponse> close() async {
    if (config.delay > Duration.zero) {
      await Future<void>.delayed(config.delay);
    }
    if (method.toUpperCase() == 'DELETE' && uri.path.endsWith('/auth/account')) {
      config.deleteAccountCompletedResponses++;
    }
    final resp = _FakeHttpClientResponse(
      config.statusCode,
      config.responseBody,
    );
    if (!_doneCompleter.isCompleted) {
      _doneCompleter.complete(resp);
    }
    return resp;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpHeaders implements HttpHeaders {
  final Map<String, List<String>> _map = {};

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _map[name.toLowerCase()] = [value.toString()];
  }

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    _map.putIfAbsent(name.toLowerCase(), () => []).add(value.toString());
  }

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _map.forEach(action);
  }

  @override
  String? value(String name) => _map[name.toLowerCase()]?.firstOrNull;

  @override
  List<String>? operator [](String name) => _map[name.toLowerCase()];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;
  @override
  final HttpHeaders headers = _FakeHttpHeaders()
    ..set('content-type', 'application/json');

  _FakeHttpClientResponse(this.statusCode, String body)
    : _bytes = utf8.encode(body);

  @override
  int get contentLength => _bytes.length;

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => statusCode == 200 ? 'OK' : 'Internal Server Error';

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([_bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void _configureViewport(
  WidgetTester tester, {
  Size logicalSize = const Size(411, 891),
  double dpr = 1.0,
  double textScale = 1.0,
}) {
  tester.view.physicalSize = Size(
    logicalSize.width * dpr,
    logicalSize.height * dpr,
  );
  tester.view.devicePixelRatio = dpr;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    AppToast.dismiss();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

Widget _buildTestApp(AuthProviderSignIn auth) {
  return ChangeNotifierProvider<AuthProviderSignIn>.value(
    value: auth,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.themeData,
      home: const HomeScreen(),
    ),
  );
}

Widget _buildRootRedWhaleApp(AuthProviderSignIn auth) {
  return ChangeNotifierProvider<AuthProviderSignIn>.value(
    value: auth,
    child: const RedWhaleApp(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppToast.dismiss();
  });

  group('1. Whale Hold-to-Dive Pointer Choreography', () {
    testWidgets(
      '1A. Short tap (80ms down/up) at exact whale center pixel shows hint toast, reverses _chargeCtrl to 0, and stops all tickers (0 FPS)',
      (WidgetTester tester) async {
        _configureViewport(tester);
        final auth = AuthProviderSignIn();
        await auth.enterGuestMode();

        await tester.pumpWidget(_buildTestApp(auth));
        await tester.pump();
        // Settle 1.2s entrance animation -> verify 0 FPS idle baseline
        await tester.pump(const Duration(milliseconds: 1300));
        expect(tester.hasRunningAnimations, isFalse);

        final whaleFinder = find.byType(RedWhaleVectorIllustration);
        expect(whaleFinder, findsOneWidget);
        final Offset whaleCenter = tester.getCenter(whaleFinder);

        // Perform exact 80ms pointer down -> up at whaleCenter (pump once to latch Ticker t=0)
        final TestGesture tapGesture = await tester.startGesture(
          whaleCenter,
          pointer: 1,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        await tapGesture.up();
        await tester.pump();

        // Hint toast must appear and DailyTaskScreen must NOT push
        expect(
          find.text(
            "Press & hold the Red Whale for 1.4s to dive into today's quest!",
          ),
          findsOneWidget,
        );
        expect(find.byType(DailyTaskScreen), findsNothing);

        // Let reverse animation (<=380ms) and playful tap bounce (1200ms) settle
        await tester.pump(const Duration(milliseconds: 1300));

        // _chargeCtrl reversed to 0 (charging subtitle absent, idle subtitle restored)
        expect(
          find.text('Keep holding… bioluminescent waves are rising'),
          findsNothing,
        );
        expect(
          find.text("Press & hold the Red Whale to dive into today's quest"),
          findsOneWidget,
        );
        // All tickers must have stopped (0 FPS idle CPU discipline!)
        expect(tester.hasRunningAnimations, isFalse);

        // Drain 3s toast timer cleanly
        await tester.pump(const Duration(seconds: 2));
      },
    );

    testWidgets(
      '1B. Partial hold (650ms) then pointer release does NOT navigate and resets cleanly so a subsequent full 1500ms hold works',
      (WidgetTester tester) async {
        _configureViewport(tester);
        final auth = AuthProviderSignIn();
        await auth.enterGuestMode();

        await tester.pumpWidget(_buildTestApp(auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));
        expect(tester.hasRunningAnimations, isFalse);

        final Offset whaleCenter = tester.getCenter(
          find.byType(RedWhaleVectorIllustration),
        );

        // Hold for 650ms (46% of 1.4s charge)
        final TestGesture partialHold = await tester.startGesture(
          whaleCenter,
          pointer: 10,
        );
        await tester.pump(); // Latch Ticker t=0
        await tester.pump(const Duration(milliseconds: 650));

        // Verify charge progressed past 0.35 (water spout enabled + charging copy visible)
        expect(
          find.text('Keep holding… bioluminescent waves are rising'),
          findsOneWidget,
        );
        final RedWhaleVectorIllustration midChargeWhale = tester.widget(
          find.byType(RedWhaleVectorIllustration),
        );
        expect(midChargeWhale.showWaterSpout, isTrue);

        // Release at 650ms
        await partialHold.up();
        await tester.pump();

        // Wait for _chargeCtrl reverse (380ms) + playful bounce (1200ms)
        await tester.pump(const Duration(milliseconds: 1400));
        expect(find.byType(DailyTaskScreen), findsNothing);
        expect(
          find.text("Press & hold the Red Whale to dive into today's quest"),
          findsOneWidget,
        );
        expect(tester.hasRunningAnimations, isFalse);

        // Drain any toast timer before subsequent full hold
        await tester.pump(const Duration(seconds: 2));

        // Subsequent full 1500ms hold must succeed cleanly
        final TestGesture fullHold = await tester.startGesture(
          whaleCenter,
          pointer: 11,
        );
        await tester.pump(); // Latch _chargeCtrl Ticker t=0
        await tester.pump(const Duration(milliseconds: 1500));
        await tester.pump(); // Latch _surgeCtrl Ticker t=0
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(); // Latch PageRouteBuilder transition t=0
        await tester.pump(const Duration(milliseconds: 400));
        await fullHold.up();
        await tester.pump();

        expect(find.byType(DailyTaskScreen), findsOneWidget);
      },
    );

    testWidgets(
      '1B-ClockAudit. Partial hold (650ms > 260ms) must NOT trigger the <260ms short-tap hint toast',
      (WidgetTester tester) async {
        _configureViewport(tester);
        final auth = AuthProviderSignIn();
        await auth.enterGuestMode();

        await tester.pumpWidget(_buildTestApp(auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));

        final Offset whaleCenter = tester.getCenter(
          find.byType(RedWhaleVectorIllustration),
        );

        final TestGesture partialHold = await tester.startGesture(
          whaleCenter,
          pointer: 15,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 650));
        await partialHold.up();
        await tester.pump();

        final bool toastShownAfter650msHold = find
            .text(
              "Press & hold the Red Whale for 1.4s to dive into today's quest!",
            )
            .evaluate()
            .isNotEmpty;

        await tester.pump(const Duration(seconds: 4));
        expect(
          toastShownAfter650msHold,
          isFalse,
          reason:
              'home_screen.dart:169,186 uses wall-clock DateTime.now() instead of _chargeCtrl elapsed progress, causing mismatch between animation progress (650ms / 46.4%) and short-tap detection (<260ms).',
        );
      },
    );

    testWidgets(
      '1C. Multi-touch simultaneous second pointer down/up while holding pointer 1 does NOT corrupt or freeze hold state',
      (WidgetTester tester) async {
        _configureViewport(tester);
        final auth = AuthProviderSignIn();
        await auth.enterGuestMode();

        await tester.pumpWidget(_buildTestApp(auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));

        final Offset whaleCenter = tester.getCenter(
          find.byType(RedWhaleVectorIllustration),
        );

        // Pointer 1 begins holding
        final TestGesture p1 = await tester.startGesture(
          whaleCenter,
          pointer: 21,
        );
        await tester.pump(); // Latch Ticker t=0
        await tester.pump(const Duration(milliseconds: 450));
        expect(
          find.text('Keep holding… bioluminescent waves are rising'),
          findsOneWidget,
        );

        // Pointer 2 touches down and lifts up simultaneously while Pointer 1 holds
        final TestGesture p2 = await tester.startGesture(
          whaleCenter + const Offset(18, -14),
          pointer: 22,
        );
        await tester.pump(const Duration(milliseconds: 150));
        await p2.up();
        await tester.pump();

        // Pointer 1 hold must still be charging uninterrupted
        expect(
          find.text('Keep holding… bioluminescent waves are rising'),
          findsOneWidget,
        );

        // Pointer 3 also taps while Pointer 1 continues holding
        final TestGesture p3 = await tester.startGesture(
          whaleCenter + const Offset(-16, 12),
          pointer: 23,
        );
        await tester.pump(const Duration(milliseconds: 100));
        await p3.up();
        await tester.pump();

        // Complete remaining hold duration for Pointer 1 (450+150+100+800 = 1500ms) + 500ms surge + transition
        await tester.pump(const Duration(milliseconds: 800));
        await tester.pump(); // Latch _surgeCtrl t=0
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(); // Latch route push transition t=0
        await tester.pump(const Duration(milliseconds: 400));
        await p1.up();
        await tester.pump();

        expect(find.byType(DailyTaskScreen), findsOneWidget);

        // Pop back to HomeScreen and test inverse multi-touch: Pointer 1 down, Pointer 2 down, Pointer 1 lifts while Pointer 2 stays down
        final Offset backCenter = tester.getCenter(
          find.byIcon(Icons.arrow_back_rounded),
        );
        await tester.tapAt(backCenter);
        await tester.pumpAndSettle();
        expect(find.byType(DailyTaskScreen), findsNothing);

        final TestGesture pA = await tester.startGesture(
          whaleCenter,
          pointer: 24,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final TestGesture pB = await tester.startGesture(
          whaleCenter + const Offset(10, 10),
          pointer: 25,
        );
        await tester.pump(const Duration(milliseconds: 100));
        // Primary pointer pA lifts while secondary pB remains pressed for 1500ms
        await pA.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1500));
        await pB.up();
        await tester.pump(const Duration(seconds: 3));

        // Must NOT navigate or freeze; tickers must settle to 0 FPS
        expect(find.byType(DailyTaskScreen), findsNothing);
        expect(tester.hasRunningAnimations, isFalse);
      },
    );

    testWidgets(
      '1D. Full 1500ms hold -> 500ms surge -> DailyTaskScreen pushes -> tap Back pixel -> HomeScreen resets cleanly and SECOND full hold-to-dive works again',
      (WidgetTester tester) async {
        _configureViewport(tester);
        final auth = AuthProviderSignIn();
        await auth.enterGuestMode();

        await tester.pumpWidget(_buildTestApp(auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));

        final Offset whaleCenter = tester.getCenter(
          find.byType(RedWhaleVectorIllustration),
        );

        // First full 1500ms hold -> 500ms surge -> DailyTaskScreen
        final TestGesture hold1 = await tester.startGesture(
          whaleCenter,
          pointer: 31,
        );
        await tester.pump(); // Latch _chargeCtrl t=0
        await tester.pump(const Duration(milliseconds: 1500));
        await tester.pump(); // Latch _surgeCtrl t=0
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(); // Latch route transition t=0
        await tester.pump(const Duration(milliseconds: 400));
        await hold1.up();
        await tester.pump();

        expect(find.byType(DailyTaskScreen), findsOneWidget);

        // Tap Back button by exact rendered pixel coordinate
        final Finder backBtn = find.byIcon(Icons.arrow_back_rounded);
        expect(backBtn, findsOneWidget);
        await tester.tapAt(tester.getCenter(backBtn));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // Verify HomeScreen reset cleanly with 0 running animations
        expect(find.byType(DailyTaskScreen), findsNothing);
        expect(
          find.text("Press & hold the Red Whale to dive into today's quest"),
          findsOneWidget,
        );
        expect(tester.hasRunningAnimations, isFalse);

        // Second full 1500ms hold -> 500ms surge -> DailyTaskScreen pushes again!
        final Offset whaleCenter2 = tester.getCenter(
          find.byType(RedWhaleVectorIllustration),
        );
        final TestGesture hold2 = await tester.startGesture(
          whaleCenter2,
          pointer: 32,
        );
        await tester.pump(); // Latch _chargeCtrl t=0
        await tester.pump(const Duration(milliseconds: 1500));
        await tester.pump(); // Latch _surgeCtrl t=0
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(); // Latch route transition t=0
        await tester.pump(const Duration(milliseconds: 400));
        await hold2.up();
        await tester.pump();

        expect(find.byType(DailyTaskScreen), findsOneWidget);
      },
    );
  });

  group('2. Critical Solid Drawer Z-Order, Scrim & Every Drawer Item Pixel Tests', () {
    testWidgets(
      '2A. Open AppDrawer via Header avatar pixel, verify NO "Ocean Home", block tap & 1600ms hold at (140, screenHeight/2) over whale, and close via scrim pixel (screenWidth-12, screenHeight/2)',
      (WidgetTester tester) async {
        const Size screenSize = Size(411, 891);
        _configureViewport(tester, logicalSize: screenSize);
        final auth = AuthProviderSignIn();
        await auth.enterGuestMode();

        await tester.pumpWidget(_buildTestApp(auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));

        // Confirm whale stage rect covers (140, screenHeight / 2) = (140, 445.5) behind the drawer
        final Rect whaleStageRect = tester.getRect(
          find
              .ancestor(
                of: find.byType(RedWhaleVectorIllustration),
                matching: find.byType(SizedBox),
              )
              .first,
        );
        final Offset overlapProbe = Offset(140, screenSize.height / 2);
        expect(whaleStageRect.contains(overlapProbe), isTrue);

        // Tap top-left profile avatar in Header by pixel coordinate
        final Finder avatarFinder = find.descendant(
          of: find.byType(Header),
          matching: find.byType(CircleAvatar),
        );
        expect(avatarFinder, findsOneWidget);
        final Offset avatarCenter = tester.getCenter(avatarFinder);
        expect(avatarCenter.dx, lessThan(60));
        expect(avatarCenter.dy, lessThan(100));

        await tester.tapAt(avatarCenter);
        await tester.pumpAndSettle();

        expect(find.byType(AppDrawer), findsOneWidget);
        // Verify "Ocean Home" strictly does NOT exist in AppDrawer
        expect(find.text('Ocean Home'), findsNothing);
        expect(find.textContaining('Ocean Home'), findsNothing);

        // Verify overlapProbe (140, 445.5) is inside the open AppDrawer
        final Rect drawerRect = tester.getRect(find.byType(AppDrawer));
        expect(drawerRect.contains(overlapProbe), isTrue);

        // 1) Perform 1600ms long-press gesture at (140, screenHeight / 2) while AppDrawer is open
        final TestGesture drawerLongHold = await tester.startGesture(
          overlapProbe,
          pointer: 41,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1600));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));

        // Whale MUST NOT charge or push DailyTaskScreen while holding over (140, screenHeight/2)
        expect(find.byType(DailyTaskScreen), findsNothing);
        expect(
          find.text('Keep holding… bioluminescent waves are rising'),
          findsNothing,
        );

        await drawerLongHold.up();
        await tester.pumpAndSettle();
        expect(find.byType(DailyTaskScreen), findsNothing);
        expect(
          find.text(
            "Press & hold the Red Whale for 1.4s to dive into today's quest!",
          ),
          findsNothing,
        );

        // If pointer-up at (140, 445.5) activated a drawer item/sheet, return cleanly to open AppDrawer on HomeScreen
        if (find.byType(MyTasksScreen).evaluate().isNotEmpty ||
            find.byType(OceanSanctuaryScreen).evaluate().isNotEmpty) {
          await tester.pageBack();
          await tester.pumpAndSettle();
        }
        if (find.text('Gentle Wave Reminders').evaluate().isNotEmpty ||
            find.text('How Red Whale Works').evaluate().isNotEmpty) {
          await tester.tapAt(const Offset(200, 80));
          await tester.pumpAndSettle();
        }
        if (find.byType(AppDrawer).evaluate().isEmpty) {
          await tester.tapAt(avatarCenter);
          await tester.pumpAndSettle();
        }
        expect(find.byType(AppDrawer), findsOneWidget);

        // 2) Perform explicit short tap at (140, screenHeight / 2) while AppDrawer is open
        await tester.tapAt(overlapProbe);
        await tester.pumpAndSettle();
        expect(find.byType(DailyTaskScreen), findsNothing);
        expect(
          find.text(
            "Press & hold the Red Whale for 1.4s to dive into today's quest!",
          ),
          findsNothing,
        );

        // Re-ensure drawer is open on HomeScreen so we can test scrim dismissal
        if (find.byType(MyTasksScreen).evaluate().isNotEmpty ||
            find.byType(OceanSanctuaryScreen).evaluate().isNotEmpty) {
          await tester.pageBack();
          await tester.pumpAndSettle();
        }
        if (find.text('Gentle Wave Reminders').evaluate().isNotEmpty ||
            find.text('How Red Whale Works').evaluate().isNotEmpty) {
          await tester.tapAt(const Offset(200, 80));
          await tester.pumpAndSettle();
        }
        if (find.byType(AppDrawer).evaluate().isEmpty) {
          await tester.tapAt(avatarCenter);
          await tester.pumpAndSettle();
        }
        expect(find.byType(AppDrawer), findsOneWidget);

        // 3) Tap scrim outside the drawer at (screenWidth - 12, screenHeight / 2)
        final Offset scrimPoint = Offset(
          screenSize.width - 12,
          screenSize.height / 2,
        );
        expect(drawerRect.contains(scrimPoint), isFalse);
        await tester.tapAt(scrimPoint);
        await tester.pumpAndSettle();

        expect(find.byType(AppDrawer), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(DailyTaskScreen), findsNothing);
      },
    );

    testWidgets(
      '2B. Guest AppDrawer item "Save Streak Forever" opens sheet, and tapping "Continue with Email" must open Email Auth sheet without unmounted context crash',
      (WidgetTester tester) async {
        _configureViewport(tester);
        final auth = AuthProviderSignIn();
        await auth.enterGuestMode();

        await tester.pumpWidget(_buildRootRedWhaleApp(auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));

        final Offset avatarCenter = tester.getCenter(
          find.descendant(
            of: find.byType(Header),
            matching: find.byType(CircleAvatar),
          ),
        );
        await tester.tapAt(avatarCenter);
        await tester.pumpAndSettle();

        final Finder saveStreakItem = find.text('Save Streak Forever');
        expect(saveStreakItem, findsOneWidget);
        await tester.tapAt(tester.getCenter(saveStreakItem));
        await tester.pumpAndSettle();

        // Save Your Streak Forever sheet opens while AppDrawer finishes closing & unmounting
        expect(find.text('Save Your Streak Forever'), findsOneWidget);
        expect(find.text('Continue with Email'), findsOneWidget);

        // Now tap "Continue with Email" by pixel coordinate inside that sheet!
        await tester.tapAt(tester.getCenter(find.text('Continue with Email')));
        await tester.pumpAndSettle();

        // Must NOT throw NullCheck / deactivated widget ancestor error and must open Email Auth modal!
        expect(tester.takeException(), isNull);
        expect(find.byType(TextField), findsWidgets);
      },
    );

    testWidgets(
      '2C. AppDrawer items: Ocean Sanctuary (then Back), My Tasks (then Back), Wave Reminders (toggle Morning 9:00 AM & Evening 8:30 PM), How It Works (dismiss), and Exit Guest Mode',
      (WidgetTester tester) async {
        _configureViewport(tester);
        final auth = AuthProviderSignIn();
        await auth.enterGuestMode();

        await tester.pumpWidget(_buildRootRedWhaleApp(auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));

        Offset getAvatarCenter() => tester.getCenter(
          find.descendant(
            of: find.byType(Header),
            matching: find.byType(CircleAvatar),
          ),
        );

        // 1. Ocean Sanctuary -> Back
        await tester.tapAt(getAvatarCenter());
        await tester.pumpAndSettle();
        await tester.tapAt(tester.getCenter(find.text('Ocean Sanctuary')));
        await tester.pumpAndSettle();
        expect(find.byType(OceanSanctuaryScreen), findsOneWidget);

        final Finder sanctuaryBack = find.byTooltip('Back');
        expect(sanctuaryBack, findsOneWidget);
        await tester.tapAt(tester.getCenter(sanctuaryBack));
        await tester.pumpAndSettle();
        expect(find.byType(OceanSanctuaryScreen), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);

        // 2. My Tasks -> Back
        await tester.tapAt(getAvatarCenter());
        await tester.pumpAndSettle();
        await tester.tapAt(tester.getCenter(find.text('My Tasks')));
        await tester.pumpAndSettle();
        expect(find.byType(MyTasksScreen), findsOneWidget);

        final Finder myTasksBack = find.byTooltip('Back');
        expect(myTasksBack, findsOneWidget);
        await tester.tapAt(tester.getCenter(myTasksBack));
        await tester.pumpAndSettle();
        expect(find.byType(MyTasksScreen), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);

        // 3. Wave Reminders -> Toggle Morning 9:00 AM & Evening 8:30 PM switches
        await tester.tapAt(getAvatarCenter());
        await tester.pumpAndSettle();
        await tester.tapAt(tester.getCenter(find.text('Wave Reminders')));
        await tester.pumpAndSettle();

        expect(find.text('Gentle Wave Reminders'), findsOneWidget);
        final Finder morningTile = find.widgetWithText(
          SwitchListTile,
          'Morning Wave (9:00 AM)',
        );
        final Finder eveningTile = find.widgetWithText(
          SwitchListTile,
          'Evening Streak Rescue (8:30 PM)',
        );
        expect(morningTile, findsOneWidget);
        expect(eveningTile, findsOneWidget);

        expect(tester.widget<SwitchListTile>(morningTile).value, isFalse);
        expect(tester.widget<SwitchListTile>(eveningTile).value, isFalse);

        // Toggle Morning ON
        await tester.tapAt(tester.getCenter(morningTile));
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(morningTile).value, isTrue);

        // Toggle Evening ON
        await tester.tapAt(tester.getCenter(eveningTile));
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(eveningTile).value, isTrue);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('redwhale_notify_morning_v2'), isTrue);
        expect(prefs.getBool('redwhale_notify_evening_v2'), isTrue);

        // Dismiss Reminders sheet via top barrier tap
        await tester.tapAt(const Offset(205, 80));
        await tester.pumpAndSettle();
        expect(find.text('Gentle Wave Reminders'), findsNothing);

        // 4. How It Works -> Dismiss
        await tester.tapAt(getAvatarCenter());
        await tester.pumpAndSettle();
        await tester.tapAt(tester.getCenter(find.text('How It Works')));
        await tester.pumpAndSettle();

        expect(find.text('How Red Whale Works'), findsOneWidget);
        expect(find.text('1. Hold to Dive In'), findsOneWidget);
        expect(
          find.text('2. Compassionate Gentle Wave Swap'),
          findsOneWidget,
        );
        expect(
          find.text('3. Earn Fish Coins & Grow Your Sanctuary'),
          findsOneWidget,
        );

        await tester.tapAt(const Offset(205, 80));
        await tester.pumpAndSettle();
        expect(find.text('How Red Whale Works'), findsNothing);

        // 5. Exit Guest Mode -> returns to LoginScreen
        await tester.tapAt(getAvatarCenter());
        await tester.pumpAndSettle();
        expect(find.text('Exit Guest Mode'), findsOneWidget);
        await tester.tapAt(tester.getCenter(find.text('Exit Guest Mode')));
        await tester.pumpAndSettle();

        expect(auth.isGuest, isFalse);
        expect(auth.hasActiveSession, isFalse);
        expect(find.byType(LoginScreen), findsOneWidget);
      },
    );

    testWidgets(
      '2D-1. Authenticated AppDrawer Delete Account dialog: Cancel keeps account, Delete (200 OK) deletes session & returns to LoginScreen (and checks footer Row layout)',
      (WidgetTester tester) async {
        _configureViewport(tester);
        final prevOverrides = HttpOverrides.current;
        final okHttp = _ConfigurableHttpOverrides(statusCode: 200);
        HttpOverrides.global = okHttp;
        addTearDown(() => HttpOverrides.global = prevOverrides);

        final auth = AuthProviderSignIn();
        await auth.applyAuthenticatedUser(
          idToken: 'fake-jwt-token',
          providerKind: 'email',
          userInfo: const UserModel(
            uid: 'u-123',
            email: 'whale@ocean.dev',
            displayName: 'Marina Diver',
            fishCoins: 14,
            streak: 6,
            maxStreak: 9,
            buoyShields: 1,
            curTaskId: 1,
            curTaskStatus: 'NOT_DONE',
          ),
        );

        await tester.pumpWidget(_buildRootRedWhaleApp(auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));

        final Offset avatarCenter = tester.getCenter(
          find.descendant(
            of: find.byType(Header),
            matching: find.byType(CircleAvatar),
          ),
        );

        // Open drawer -> verify authenticated state ("Log out" & "Delete account", NO "Save Streak Forever")
        await tester.tapAt(avatarCenter);
        await tester.pumpAndSettle();
        expect(find.text('Save Streak Forever'), findsNothing);
        expect(find.text('Log out'), findsOneWidget);
        expect(find.text('Delete account'), findsOneWidget);

        // 1. Tap Delete account -> Tap Cancel
        await tester.tapAt(tester.getCenter(find.text('Delete account')));
        await tester.pumpAndSettle();
        expect(find.text('Delete Account?'), findsOneWidget);

        await tester.tapAt(tester.getCenter(find.text('Cancel')));
        await tester.pumpAndSettle();
        expect(find.text('Delete Account?'), findsNothing);
        expect(auth.isAuthenticated, isTrue);
        expect(okHttp.deleteAccountCalls, 0);

        // 2. Tap Delete account -> Tap Delete (200 OK)
        await tester.tapAt(tester.getCenter(find.text('Delete account')));
        await tester.pumpAndSettle();
        await tester.tapAt(tester.getCenter(find.text('Delete')));
        await tester.pumpAndSettle();

        expect(okHttp.deleteAccountCompletedResponses, 1);
        expect(auth.isAuthenticated, isFalse);
        expect(find.byType(LoginScreen), findsOneWidget);
      },
    );

    testWidgets(
      '2D-2. Authenticated AppDrawer Delete Account failure after 350ms network RTT must show error toast instead of swallowing it on unmounted drawer context',
      (WidgetTester tester) async {
        // Use wide enough drawer (540px * 0.78 -> clamped 340px, still audit toast failure cleanly)
        _configureViewport(tester, logicalSize: const Size(540, 891));
        final prevOverrides = HttpOverrides.current;
        final failingHttp = _ConfigurableHttpOverrides(
          statusCode: 500,
          delay: const Duration(milliseconds: 600),
          responseBody: '{"detail":"Backend unavailable"}',
        );
        HttpOverrides.global = failingHttp;
        addTearDown(() => HttpOverrides.global = prevOverrides);

        final auth = AuthProviderSignIn();
        await auth.applyAuthenticatedUser(
          idToken: 'fake-jwt-token',
          providerKind: 'email',
          userInfo: const UserModel(
            uid: 'u-123',
            email: 'whale@ocean.dev',
            displayName: 'Marina Diver',
            fishCoins: 14,
            streak: 6,
            maxStreak: 9,
            buoyShields: 1,
            curTaskId: 1,
            curTaskStatus: 'NOT_DONE',
          ),
        );

        await tester.pumpWidget(_buildRootRedWhaleApp(auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));

        final Offset avatarCenter = tester.getCenter(
          find.descendant(
            of: find.byType(Header),
            matching: find.byType(CircleAvatar),
          ),
        );
        await tester.tapAt(avatarCenter);
        await tester.pumpAndSettle();

        await tester.tapAt(tester.getCenter(find.text('Delete account')));
        await tester.pumpAndSettle();
        await tester.tapAt(tester.getCenter(find.text('Delete')));
        await tester.pump();
        for (int i = 0; i < 16; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        await tester.pumpAndSettle();

        expect(failingHttp.deleteAccountCompletedResponses, 1);
        expect(auth.isAuthenticated, isTrue);
        expect(
          find.textContaining('Could not delete account'),
          findsOneWidget,
          reason:
              'app_drawer.dart:206 pops AppDrawer before awaiting auth.deleteAccount(), so once drawer finishes closing (~250ms), context.mounted is false and delete-account failure toast is swallowed!',
        );
      },
    );
  });

  group('3. Header Progress Pill & Nighttime Sleeping Whale', () {
    testWidgets(
      '3A. Tap top-right Coins/Streak pill in Header by pixel coordinate -> opens "Your Ocean Progress" sheet -> tap "Visit Fish Coin Ocean Sanctuary"',
      (WidgetTester tester) async {
        const Size screenSize = Size(411, 891);
        _configureViewport(tester, logicalSize: screenSize);
        final auth = AuthProviderSignIn();
        await auth.applyAuthenticatedUser(
          idToken: 'fake-jwt-token',
          providerKind: 'email',
          userInfo: const UserModel(
            uid: 'u-777',
            email: 'coral@ocean.dev',
            displayName: 'Coral Explorer',
            fishCoins: 23,
            streak: 8,
            maxStreak: 15,
            buoyShields: 2,
            curTaskId: 1,
            curTaskStatus: 'NOT_DONE',
          ),
        );

        await tester.pumpWidget(_buildTestApp(auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));

        // Locate top-right Coins/Streak pill inside Header and tap its center pixel
        final Finder streakIconInHeader = find.descendant(
          of: find.byType(Header),
          matching: find.byIcon(Icons.local_fire_department_rounded),
        );
        expect(streakIconInHeader, findsOneWidget);
        final Offset pillCenter = tester.getCenter(streakIconInHeader);
        expect(pillCenter.dx, greaterThan(screenSize.width - 140));
        expect(pillCenter.dy, lessThan(100));

        await tester.tapAt(pillCenter);
        await tester.pumpAndSettle();

        expect(find.text('Your Ocean Progress'), findsOneWidget);
        expect(find.text('Fish Coins'), findsOneWidget);
        expect(find.text('Day Streak'), findsOneWidget);
        expect(find.text('Streak Buoys'), findsOneWidget);
        expect(find.text('2/2'), findsOneWidget);

        final Finder visitSanctuaryBtn = find.text(
          'Visit Fish Coin Ocean Sanctuary',
        );
        expect(visitSanctuaryBtn, findsOneWidget);
        await tester.tapAt(tester.getCenter(visitSanctuaryBtn));
        await tester.pumpAndSettle();

        expect(find.byType(OceanSanctuaryScreen), findsOneWidget);
      },
    );

    testWidgets(
      '3B. Nighttime Sleeping Whale (curTaskStatus == DONE): renders at 0 FPS, tapping center pixel triggers soft chirp toast, and tapping "View Wave Pulse & Polaroid Postcard" opens DailyTaskScreen',
      (WidgetTester tester) async {
        _configureViewport(tester, logicalSize: const Size(540, 891));
        final auth = AuthProviderSignIn();
        await auth.enterGuestMode();
        auth.applyTaskSubmissionResult({
          'fish_coins': 5,
          'cur_streak': 4,
          'max_streak': 4,
          'cur_task_status': 'DONE',
        });

        await tester.pumpWidget(_buildTestApp(auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));

        // 0 FPS idle CPU discipline in Nighttime Sleeping Whale mode
        expect(tester.hasRunningAnimations, isFalse);

        final RedWhaleVectorIllustration whaleWidget = tester.widget(
          find.byType(RedWhaleVectorIllustration),
        );
        expect(whaleWidget.isSleeping, isTrue);
        expect(whaleWidget.showWaterSpout, isFalse);
        expect(find.byIcon(Icons.nights_stay_rounded), findsOneWidget);
        expect(
          find.text(
            'Your Red Whale is sleeping peacefully under the moonlight.',
          ),
          findsOneWidget,
        );

        // Tap sleeping whale center pixel -> chirp toast
        final Offset whaleCenter = tester.getCenter(
          find.byType(RedWhaleVectorIllustration),
        );
        await tester.tapAt(whaleCenter);
        await tester.pump();

        expect(
          find.textContaining('Whale chirps softly… resting until 12:00 AM'),
          findsOneWidget,
        );
        expect(find.byType(DailyTaskScreen), findsNothing);

        // Settle playful bounce (1.2s) & 2s chirp toast -> returns to 0 FPS
        await tester.pump(const Duration(milliseconds: 2200));
        expect(tester.hasRunningAnimations, isFalse);

        // Tap "View Wave Pulse & Polaroid Postcard" by exact pixel center
        final Finder postcardBtn = find.text(
          'View Wave Pulse & Polaroid Postcard',
        );
        expect(postcardBtn, findsOneWidget);
        await tester.tapAt(tester.getCenter(postcardBtn));
        await tester.pumpAndSettle();

        expect(find.byType(DailyTaskScreen), findsOneWidget);
        expect(find.text('ALL SET TODAY'), findsOneWidget);
      },
    );

    testWidgets(
      '3C. Adversarial Hit-Test: While sleeping whale chirp AppToast is visible at bottom, pixel-tapping "View Wave Pulse & Polaroid Postcard" must NOT be blocked by non-interactive toast overlay',
      (WidgetTester tester) async {
        _configureViewport(tester, logicalSize: const Size(540, 891));
        final auth = AuthProviderSignIn();
        await auth.enterGuestMode();
        auth.applyTaskSubmissionResult({
          'fish_coins': 5,
          'cur_streak': 4,
          'max_streak': 4,
          'cur_task_status': 'DONE',
        });

        await tester.pumpWidget(_buildTestApp(auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));

        // 1. Tap sleeping whale -> chirp AppToast appears at bottom: 24
        await tester.tapAt(
          tester.getCenter(find.byType(RedWhaleVectorIllustration)),
        );
        await tester.pump();
        expect(
          find.textContaining('Whale chirps softly… resting until 12:00 AM'),
          findsOneWidget,
        );

        // 2. Immediately (within 300ms while toast is still visible!) tap "View Wave Pulse & Polaroid Postcard" at bottom of HomeScreen
        await tester.pump(const Duration(milliseconds: 300));
        final Finder postcardBtn = find.text(
          'View Wave Pulse & Polaroid Postcard',
        );
        await tester.tapAt(tester.getCenter(postcardBtn));
        await tester.pumpAndSettle();

        // Drain remaining toast timer
        await tester.pump(const Duration(seconds: 2));

        expect(
          find.byType(DailyTaskScreen),
          findsOneWidget,
          reason:
              'app_toast.dart renders a full-width rootOverlay Positioned Container at bottom: 24 WITHOUT IgnorePointer, intercepting and swallowing pixel clicks on HomeScreen bottom CTA!',
        );
      },
    );
  });

  group('4. Extreme Font Scale (2.0x) & Tiny / Landscape Viewport Overflow Audits', () {
    testWidgets(
      '4A. HomeScreen + Header + AppDrawer at 2.0x font scale (Awake, DONE & Authenticated Drawer)',
      (WidgetTester tester) async {
        _configureViewport(
          tester,
          logicalSize: const Size(390, 844),
          textScale: 2.0,
        );
        final auth = AuthProviderSignIn();
        await auth.applyAuthenticatedUser(
          idToken: 'fake-jwt-token',
          providerKind: 'email',
          userInfo: const UserModel(
            uid: 'u-200',
            email: 'accessibility@ocean.dev',
            displayName: 'Accessibility Tester',
            fishCoins: 128,
            streak: 42,
            maxStreak: 64,
            buoyShields: 2,
            curTaskId: 1,
            curTaskStatus: 'NOT_DONE',
          ),
        );

        await tester.pumpWidget(_buildTestApp(auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));
        expect(tester.takeException(), isNull);

        // Open AppDrawer at 2.0x font scale
        final Offset avatarCenter = tester.getCenter(
          find.descendant(
            of: find.byType(Header),
            matching: find.byType(CircleAvatar),
          ),
        );
        await tester.tapAt(avatarCenter);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Close AppDrawer and check Nighttime DONE state at 2.0x font scale
        await tester.tapAt(const Offset(378, 422));
        await tester.pumpAndSettle();
        auth.applyTaskSubmissionResult({
          'fish_coins': 129,
          'cur_streak': 43,
          'max_streak': 64,
          'cur_task_status': 'DONE',
        });
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '4B. HomeScreen + Header + AppDrawer at 320x568 tiny viewport (iPhone SE 1st Gen)',
      (WidgetTester tester) async {
        _configureViewport(
          tester,
          logicalSize: const Size(320, 568),
          textScale: 1.0,
        );
        final auth = AuthProviderSignIn();
        await auth.enterGuestMode();

        await tester.pumpWidget(_buildTestApp(auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));
        expect(tester.takeException(), isNull);

        // Open AppDrawer on 320x568
        final Offset avatarCenter = tester.getCenter(
          find.descendant(
            of: find.byType(Header),
            matching: find.byType(CircleAvatar),
          ),
        );
        await tester.tapAt(avatarCenter);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Close via scrim at (320 - 12, 568 / 2) = (308, 284)
        await tester.tapAt(const Offset(308, 284));
        await tester.pumpAndSettle();
        expect(find.byType(AppDrawer), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '4C. HomeScreen + Header + AppDrawer at 800x360 compact landscape viewport',
      (WidgetTester tester) async {
        _configureViewport(
          tester,
          logicalSize: const Size(800, 360),
          textScale: 1.0,
        );
        final auth = AuthProviderSignIn();
        await auth.enterGuestMode();

        await tester.pumpWidget(_buildTestApp(auth));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1300));
        expect(tester.takeException(), isNull);

        // Open AppDrawer on 800x360 landscape
        final Offset avatarCenter = tester.getCenter(
          find.descendant(
            of: find.byType(Header),
            matching: find.byType(CircleAvatar),
          ),
        );
        await tester.tapAt(avatarCenter);
        await tester.pumpAndSettle();
        expect(find.byType(AppDrawer), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Close via scrim at (800 - 12, 360 / 2) = (788, 180)
        await tester.tapAt(const Offset(788, 180));
        await tester.pumpAndSettle();
        expect(find.byType(AppDrawer), findsNothing);
        expect(tester.takeException(), isNull);

        // Open Header Progress Sheet in 800x360 landscape
        final Offset pillCenter = tester.getCenter(
          find.descendant(
            of: find.byType(Header),
            matching: find.byIcon(Icons.local_fire_department_rounded),
          ),
        );
        await tester.tapAt(pillCenter);
        await tester.pumpAndSettle();
        expect(find.text('Your Ocean Progress'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

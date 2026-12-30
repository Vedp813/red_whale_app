import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:red_whale/models/task_model.dart';
import 'package:red_whale/models/user_model.dart';
import 'package:red_whale/provider/auth_provider_signin.dart';
import 'package:red_whale/screens/my_tasks_screen.dart';
import 'package:red_whale/screens/ocean_sanctuary_screen.dart';
import 'package:red_whale/theme/app_theme.dart';
import 'package:red_whale/widgets/app_toast.dart';
import 'package:red_whale/widgets/vector_whale_art.dart';

// ---------------------------------------------------------------------------
// Mock HTTP Infrastructure for Black-Box Authenticated Pagination & Sync Tests
// ---------------------------------------------------------------------------

typedef MockHttpHandler = Future<({int statusCode, String body})> Function(
  String method,
  Uri uri,
  String requestBody,
);

class _QaHttpOverrides extends HttpOverrides {
  final MockHttpHandler handler;

  _QaHttpOverrides(this.handler);

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _FakeHttpClient(handler);
  }
}

class _FakeHttpClient implements HttpClient {
  final MockHttpHandler handler;
  _FakeHttpClient(this.handler);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _FakeHttpClientRequest(method, url, handler);
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);

  @override
  Future<HttpClientRequest> putUrl(Uri url) => openUrl('PUT', url);

  @override
  Future<HttpClientRequest> deleteUrl(Uri url) => openUrl('DELETE', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpClientRequest implements HttpClientRequest {
  final String _method;
  final Uri _uri;
  final MockHttpHandler _handler;
  final _FakeHttpHeaders _headers = _FakeHttpHeaders();
  final BytesBuilder _bodyBytes = BytesBuilder();

  _FakeHttpClientRequest(this._method, this._uri, this._handler);

  @override
  String get method => _method;

  @override
  Uri get uri => _uri;

  @override
  HttpHeaders get headers => _headers;

  @override
  Encoding encoding = utf8;

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  int contentLength = -1;

  @override
  bool persistentConnection = true;

  @override
  void add(List<int> data) {
    _bodyBytes.add(data);
  }

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await for (final chunk in stream) {
      _bodyBytes.add(chunk);
    }
  }

  @override
  void write(Object? object) {
    if (object != null) {
      _bodyBytes.add(encoding.encode(object.toString()));
    }
  }

  @override
  Future<HttpClientResponse> close() async {
    final reqBody = utf8.decode(_bodyBytes.takeBytes(), allowMalformed: true);
    final res = await _handler(_method, _uri, reqBody);
    return _FakeHttpClientResponse(res.statusCode, utf8.encode(res.body));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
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
  String? value(String name) {
    final vals = _map[name.toLowerCase()];
    return (vals == null || vals.isEmpty) ? null : vals.first;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;
  final HttpHeaders _headers = _FakeHttpHeaders();

  _FakeHttpClientResponse(this.statusCode, this._bytes);

  @override
  int get contentLength => _bytes.length;

  @override
  HttpHeaders get headers => _headers;

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => true;

  @override
  String get reasonPhrase => statusCode == 200 ? 'OK' : 'ERR';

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
  dynamic noSuchMethod(Invocation invocation) => null;
}

// ---------------------------------------------------------------------------
// Real Coordinate Pixel-Click & Viewport Helpers
// ---------------------------------------------------------------------------

Widget _buildTestHost({
  required AuthProviderSignIn auth,
  required Widget child,
  double textScale = 1.0,
}) {
  return ChangeNotifierProvider<AuthProviderSignIn>.value(
    value: auth,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.themeData,
      builder: (context, appChild) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
          child: appChild!,
        );
      },
      home: child,
    ),
  );
}

void _configureViewport(
  WidgetTester tester, {
  required double width,
  required double height,
}) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = Size(width, height);
  addTearDown(() {
    AppToast.dismiss();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

/// Finds the exact catalog `ElevatedButton` inside the card row for [cardTitle],
/// disambiguating even when [cardTitle] also appears in the live preview header.
Finder _catalogActionButtonFor(String cardTitle) {
  final cardRow = find.ancestor(
    of: find.text(cardTitle),
    matching: find.byWidgetPredicate(
      (w) => w is Row && w.children.any((c) => c is ConstrainedBox),
    ),
  );
  return find.descendant(of: cardRow, matching: find.byType(ElevatedButton));
}

/// Scrolls the [ListView] until [target] is comfortably visible inside the safe
/// middle band of the viewport, then performs a REAL pixel tap at `getCenter`.
Future<void> _scrollAndPixelTap(
  WidgetTester tester,
  Finder target, {
  Finder? scrollableFinder,
}) async {
  final listFinder = scrollableFinder ?? find.byType(Scrollable).first;
  if (target.evaluate().isEmpty) {
    final state = tester.state<ScrollableState>(listFinder);
    state.position.jumpTo(0);
    await tester.pump();
    await tester.scrollUntilVisible(
      target,
      120.0,
      scrollable: listFinder,
    );
    await tester.pump();
  }

  // Ensure target center is not obscured by top AppBar or bottom edge (Duration.zero avoids FakeAsync Ticker deadlock)
  await Scrollable.ensureVisible(
    tester.element(target),
    alignment: 0.45,
  );
  await tester.pumpAndSettle();

  expect(target, findsOneWidget);
  final center = tester.getCenter(target);
  await tester.tapAt(center);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<AuthProviderSignIn> _seedGuestAuth({
  required int credits,
  int streak = 0,
  int maxStreak = 0,
  int buoyShields = 0,
  List<String> unlockedThemes = const ['classic_deep'],
  String activeTheme = 'classic_deep',
  List<String> unlockedCompanions = const [],
  String? activeCompanion,
  String? lastCompletedLocalDate,
  List<TaskSubmissionItem> guestHistory = const [],
}) async {
  SharedPreferences.setMockInitialValues({
    'redwhale_is_guest_v2': true,
    'redwhale_guest_state_v2': jsonEncode({
      'credits': credits,
      'streak': streak,
      'max_streak': maxStreak,
      'buoy_shields': buoyShields,
      'unlocked_themes': unlockedThemes,
      'active_theme': activeTheme,
      'unlocked_companions': unlockedCompanions,
      'active_companion': activeCompanion,
      'last_completed_local_date': lastCompletedLocalDate,
      'guest_history': guestHistory.map((e) => e.toJson()).toList(),
    }),
  });
  final auth = AuthProviderSignIn();
  await auth.bootstrap();
  return auth;
}

/// Scrolls a scrollable screen from top to bottom in discrete real drag gestures,
/// asserting zero `tester.takeException()` errors at every scroll stop.
Future<void> _scrollTopToBottomCheckingExceptions(WidgetTester tester) async {
  final firstException = tester.takeException();
  expect(firstException, isNull, reason: 'Exception during initial render');

  final listFinder = find.byType(ListView);
  expect(listFinder, findsOneWidget);

  for (int i = 0; i < 12; i++) {
    await tester.drag(listFinder, const Offset(0, -240));
    await tester.pump(const Duration(milliseconds: 80));
    final err = tester.takeException();
    expect(err, isNull, reason: 'Exception on downward scroll step $i');
  }

  for (int i = 0; i < 6; i++) {
    await tester.drag(listFinder, const Offset(0, 480));
    await tester.pump(const Duration(milliseconds: 80));
    final err = tester.takeException();
    expect(err, isNull, reason: 'Exception on upward scroll step $i');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // =========================================================================
  // GROUP 1: OceanSanctuaryScreen — Fish Coin Economy & Pixel-Click Boundaries
  // =========================================================================
  group('1. OceanSanctuaryScreen — Fish Coin Economy & Boundaries', () {
    testWidgets(
      '1.1 With 0 Fish Coins: clicking all 8 paid unlock buttons keeps credits=0, buoyShields=0, and shows clean info toasts',
      (tester) async {
        _configureViewport(tester, width: 390, height: 844);
        final auth = await _seedGuestAuth(credits: 0);
        addTearDown(auth.dispose);

        await tester.pumpWidget(
          _buildTestHost(auth: auth, child: const OceanSanctuaryScreen()),
        );
        await tester.pumpAndSettle();

        expect(auth.credits, 0);
        expect(auth.buoyShields, 0);
        expect(find.text('0 Coins'), findsOneWidget);

        // 1. Streak Buoy Shield (5 coins)
        final buoyBtn = find.widgetWithText(
          ElevatedButton,
          'Add Streak Buoy Shield · 5 Fish Coins',
        );
        await _scrollAndPixelTap(tester, buoyBtn);
        expect(auth.credits, 0);
        expect(auth.buoyShields, 0);
        expect(find.text('Need 5 Fish Coins to unlock.'), findsOneWidget);
        AppToast.dismiss();
        await tester.pump();

        // 2-5. All 4 Paid Ocean Depth Themes
        final paidThemes = [
          ('Sunlight Coral', 10),
          ('Kelp Forest', 15),
          ('Bioluminescent Abyss', 20),
          ('Aurora Arctic', 25),
        ];
        for (final (name, cost) in paidThemes) {
          final btn = _catalogActionButtonFor(name);
          await _scrollAndPixelTap(tester, btn);
          expect(auth.credits, 0, reason: '$name must not deduct from 0 coins');
          expect(auth.unlockedThemes, ['classic_deep']);
          expect(auth.activeTheme, 'classic_deep');
          expect(find.text('Need $cost Fish Coins to unlock.'), findsOneWidget);
          AppToast.dismiss();
          await tester.pump();
        }

        // 6-8. All 3 Reef Companions
        final companions = [
          ('Friendly Sea Turtle', 15),
          ('Gentle Manta Ray', 15),
          ('Playful Sea Otter', 15),
        ];
        for (final (name, cost) in companions) {
          final btn = _catalogActionButtonFor(name);
          await _scrollAndPixelTap(tester, btn);
          expect(auth.credits, 0, reason: '$name must not deduct from 0 coins');
          expect(auth.unlockedCompanions, isEmpty);
          expect(auth.activeCompanion, isNull);
          expect(find.text('Need $cost Fish Coins to unlock.'), findsOneWidget);
          AppToast.dismiss();
          await tester.pump();
        }

        await tester.pump(const Duration(seconds: 4));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '1.2 With 150 Fish Coins Guest snapshot: buy 2 buoys (max 2 disabled), unlock & equip all 4 themes + free Classic Deep re-equip, unlock all 3 companions + Resting unequip removes ReefCompanionVector from preview',
      (tester) async {
        _configureViewport(tester, width: 390, height: 844);
        final auth = await _seedGuestAuth(credits: 150, streak: 4, maxStreak: 6);
        addTearDown(auth.dispose);

        await tester.pumpWidget(
          _buildTestHost(auth: auth, child: const OceanSanctuaryScreen()),
        );
        await tester.pumpAndSettle();

        Finder livePreviewCompanion([String? expectedId]) {
          return find.byWidgetPredicate(
            (w) =>
                w is ReefCompanionVector &&
                w.size == 36 &&
                (expectedId == null || w.companionId == expectedId),
          );
        }

        expect(auth.credits, 150);
        expect(find.text('150 Coins'), findsOneWidget);
        expect(livePreviewCompanion(), findsNothing);

        // --- Buy 1st Streak Buoy Shield (150 -> 145, 1/2) ---
        final buoyBtn1 = find.widgetWithText(
          ElevatedButton,
          'Add Streak Buoy Shield · 5 Fish Coins',
        );
        await _scrollAndPixelTap(tester, buoyBtn1);
        expect(auth.credits, 145);
        expect(auth.buoyShields, 1);
        expect(find.text('145 Coins'), findsOneWidget);
        expect(find.text('Active Buoys: 1 / 2 max'), findsOneWidget);
        expect(find.text('🛟 1/2 Streak Buoy Shields active'), findsOneWidget);
        expect(find.text('Unlocked Streak Buoy Shield!'), findsOneWidget);
        AppToast.dismiss();
        await tester.pump();

        // --- Buy 2nd Streak Buoy Shield (145 -> 140, 2/2, disabled) ---
        final buoyBtn2 = find.widgetWithText(
          ElevatedButton,
          'Add Streak Buoy Shield · 5 Fish Coins',
        );
        await _scrollAndPixelTap(tester, buoyBtn2);
        expect(auth.credits, 140);
        expect(auth.buoyShields, 2);
        expect(find.text('140 Coins'), findsOneWidget);
        expect(find.text('Active Buoys: 2 / 2 max'), findsOneWidget);
        expect(find.text('🛟 2/2 Streak Buoy Shields active'), findsOneWidget);

        final maxBuoyBtn = find.widgetWithText(
          ElevatedButton,
          'Max 2 Buoys Active',
        );
        expect(maxBuoyBtn, findsOneWidget);
        expect(tester.widget<ElevatedButton>(maxBuoyBtn).onPressed, isNull);

        // Pixel-tap the disabled button -> must remain 140 coins and 2 buoys
        await tester.tapAt(tester.getCenter(maxBuoyBtn));
        await tester.pump(const Duration(milliseconds: 100));
        expect(auth.credits, 140);
        expect(auth.buoyShields, 2);
        AppToast.dismiss();
        await tester.pump();

        // --- Unlock & equip all 4 paid Ocean Depth Themes (10, 15, 20, 25) ---
        final themeSteps = [
          ('Sunlight Coral', 'sunlight_coral', 10, 130),
          ('Kelp Forest', 'kelp_forest', 15, 115),
          ('Bioluminescent Abyss', 'bioluminescent_abyss', 20, 95),
          ('Aurora Arctic', 'aurora_arctic', 25, 70),
        ];

        for (final (label, id, _, expectedRemaining) in themeSteps) {
          final btn = _catalogActionButtonFor(label);
          await _scrollAndPixelTap(tester, btn);
          expect(auth.credits, expectedRemaining, reason: 'After $label');
          expect(auth.activeTheme, id);
          expect(auth.unlockedThemes, contains(id));
          expect(find.text('$expectedRemaining Coins'), findsOneWidget);
          expect(
            find.descendant(of: btn, matching: find.text('Active')),
            findsOneWidget,
          );
          expect(tester.widget<ElevatedButton>(btn).onPressed, isNull);
          AppToast.dismiss();
          await tester.pump();
        }

        // --- Re-equip Classic Deep Ocean (verify re-equipping costs 0 coins!) ---
        final classicBtn = _catalogActionButtonFor('Classic Deep Ocean');
        await _scrollAndPixelTap(tester, classicBtn);
        expect(auth.activeTheme, 'classic_deep');
        expect(auth.credits, 70, reason: 'Re-equipping Classic Deep must cost 0');
        expect(find.text('Classic Deep Ocean active!'), findsOneWidget);
        AppToast.dismiss();
        await tester.pump();

        // Re-equip an unlocked paid theme (Sunlight Coral) -> also 0 coins, then back to Classic Deep
        final coralBtn = _catalogActionButtonFor('Sunlight Coral');
        await _scrollAndPixelTap(tester, coralBtn);
        expect(auth.activeTheme, 'sunlight_coral');
        expect(auth.credits, 70, reason: 'Re-equipping unlocked theme costs 0');
        AppToast.dismiss();
        await tester.pump();

        await _scrollAndPixelTap(tester, classicBtn);
        expect(auth.activeTheme, 'classic_deep');
        expect(auth.credits, 70);
        AppToast.dismiss();
        await tester.pump();

        // --- Unlock all 3 Reef Companions (15 coins each: 70 -> 55 -> 40 -> 25) ---
        final companionSteps = [
          ('Friendly Sea Turtle', 'sea_turtle', 55),
          ('Gentle Manta Ray', 'manta_ray', 40),
          ('Playful Sea Otter', 'sea_otter', 25),
        ];

        for (final (label, id, expectedRemaining) in companionSteps) {
          final btn = _catalogActionButtonFor(label);
          await _scrollAndPixelTap(tester, btn);
          expect(auth.credits, expectedRemaining, reason: 'After $label');
          expect(auth.activeCompanion, id);
          expect(auth.unlockedCompanions, contains(id));
          expect(
            find.descendant(of: btn, matching: find.text('Resting')),
            findsOneWidget,
          );

          // Jump back to top (offset 0) to verify Live Preview shows exact active ReefCompanionVector
          final scrollableState = tester.state<ScrollableState>(
            find.byType(Scrollable).first,
          );
          scrollableState.position.jumpTo(0);
          await tester.pumpAndSettle();
          expect(livePreviewCompanion(id), findsOneWidget);
          expect(livePreviewCompanion(), findsOneWidget);
          AppToast.dismiss();
          await tester.pump();
        }

        // Switch active companion via 'Invite' on Friendly Sea Turtle (0 coin cost)
        final turtleBtn = _catalogActionButtonFor('Friendly Sea Turtle');
        await _scrollAndPixelTap(tester, turtleBtn);
        expect(auth.credits, 25);
        expect(auth.activeCompanion, 'sea_turtle');
        expect(
          find.descendant(of: turtleBtn, matching: find.text('Resting')),
          findsOneWidget,
        );
        AppToast.dismiss();
        await tester.pump();

        // Click "Resting" on active Friendly Sea Turtle to unequip back to null (Solo Whale)
        await _scrollAndPixelTap(tester, turtleBtn);
        expect(auth.activeCompanion, isNull);
        expect(auth.credits, 25);
        expect(find.text('Solo Whale active!'), findsOneWidget);
        expect(
          find.descendant(of: turtleBtn, matching: find.text('Invite')),
          findsOneWidget,
        );

        // Jump back to top (offset 0) and verify ReefCompanionVector completely disappeared from Live Preview!
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        expect(livePreviewCompanion(), findsNothing);

        // Verify SharedPreferences snapshot persisted exact state
        final prefs = await SharedPreferences.getInstance();
        final persisted = jsonDecode(
          prefs.getString('redwhale_guest_state_v2')!,
        ) as Map<String, dynamic>;
        expect(persisted['credits'], 25);
        expect(persisted['buoy_shields'], 2);
        expect(persisted['active_theme'], 'classic_deep');
        expect(persisted['active_companion'], isNull);
        expect((persisted['unlocked_themes'] as List).length, 5);
        expect((persisted['unlocked_companions'] as List).length, 3);

        await tester.pump(const Duration(seconds: 4));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '1.3 Adversarial Hit-Test: Rapid consecutive clicks at bottom of OceanSanctuaryScreen while AppToast overlay is displayed must NOT block bottom companion button',
      (tester) async {
        _configureViewport(tester, width: 390, height: 844);
        final auth = await _seedGuestAuth(credits: 30);
        addTearDown(auth.dispose);

        await tester.pumpWidget(
          _buildTestHost(auth: auth, child: const OceanSanctuaryScreen()),
        );
        await tester.pumpAndSettle();

        // Drag all the way to the true bottom of the lazy ListView as a real user does
        for (int i = 0; i < 6; i++) {
          await tester.drag(find.byType(ListView), const Offset(0, -350));
          await tester.pump(const Duration(milliseconds: 50));
        }
        await tester.pumpAndSettle();

        // 1. User pixel-taps Gentle Manta Ray (15 Coins) -> triggers 3-second AppToast at bottom: 24
        final mantaBtn = _catalogActionButtonFor('Gentle Manta Ray');
        expect(mantaBtn, findsOneWidget);
        await tester.tapAt(tester.getCenter(mantaBtn));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(auth.credits, 15);
        expect(auth.activeCompanion, 'manta_ray');
        expect(find.text('Unlocked Gentle Manta Ray!'), findsOneWidget);

        // 2. Immediately (within the 3s toast window, WITHOUT dismissing toast!),
        // user pixel-taps Playful Sea Otter's '15 Coins' button at the bottom of the screen!
        final otterBtn = _catalogActionButtonFor('Playful Sea Otter');
        expect(otterBtn, findsOneWidget);
        final otterCenter = tester.getCenter(otterBtn);
        await tester.tapAt(otterCenter);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));

        await tester.pump(const Duration(seconds: 4));

        // Non-interactive toast notification must NOT intercept and swallow touches on buttons beneath it!
        expect(
          auth.unlockedCompanions,
          contains('sea_otter'),
          reason:
              'Real pixel tap at $otterCenter on Playful Sea Otter button was swallowed by the overlapping non-interactive AppToast overlay (missing IgnorePointer)!',
        );
        expect(auth.credits, 0);
      },
    );

    testWidgets(
      '1.4 Adversarial Rapid Double-Tap: _busyItemKey prevents duplicate async unlock requests',
      (tester) async {
        _configureViewport(tester, width: 390, height: 844);
        SharedPreferences.setMockInitialValues({});
        int unlockCalls = 0;

        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = _QaHttpOverrides((method, uri, body) async {
          if (uri.path.endsWith('/sanctuary/unlock')) {
            unlockCalls += 1;
            await Future<void>.delayed(const Duration(milliseconds: 250));
            return (
              statusCode: 200,
              body: jsonEncode({
                'uid': 'u1',
                'fish_coins': 10,
                'cur_streak': 2,
                'max_streak': 2,
                'buoy_shields': 0,
                'unlocked_themes': ['classic_deep', 'sunlight_coral'],
                'active_theme': 'sunlight_coral',
                'unlocked_companions': <String>[],
                'active_companion': null,
                'cur_task_id': 0,
                'cur_task_status': 'NOT_DONE',
              }),
            );
          }
          return (statusCode: 200, body: '{}');
        });
        addTearDown(() => HttpOverrides.global = prevOverrides);

        final auth = AuthProviderSignIn();
        addTearDown(auth.dispose);
        await auth.applyAuthenticatedUser(
          idToken: 'test-email-jwt',
          providerKind: 'email',
          userInfo: const UserModel(
            uid: 'u1',
            fishCoins: 20,
            streak: 2,
            maxStreak: 2,
            curTaskId: 0,
            curTaskStatus: 'NOT_DONE',
          ),
        );

        await tester.pumpWidget(
          _buildTestHost(auth: auth, child: const OceanSanctuaryScreen()),
        );
        await tester.pumpAndSettle();

        final coralBtn = _catalogActionButtonFor('Sunlight Coral');
        await Scrollable.ensureVisible(
          tester.element(coralBtn),
          alignment: 0.4,
        );
        await tester.pumpAndSettle();

        final pt = tester.getCenter(coralBtn);
        // Rapid double-tap 20ms apart while first HTTP request is still in-flight
        await tester.tapAt(pt);
        await tester.pump(const Duration(milliseconds: 20));
        await tester.tapAt(pt);
        await tester.pump(const Duration(milliseconds: 400));

        expect(unlockCalls, 1);
        expect(auth.credits, 10);
        expect(auth.activeTheme, 'sunlight_coral');
        await tester.pump(const Duration(seconds: 4));
      },
    );

    testWidgets(
      '1.5 Adversarial Economy Guard: equipSanctuaryItem must reject equipping an UNLOCKED=false companion when Guest has 0 coins',
      (tester) async {
        final auth = await _seedGuestAuth(credits: 0);
        addTearDown(auth.dispose);

        // Theme properly checks _unlockedThemes.contains(itemId)
        await auth.equipSanctuaryItem(
          itemType: 'theme',
          itemId: 'aurora_arctic',
        );
        expect(auth.activeTheme, 'classic_deep');

        // Companion MUST likewise check _unlockedCompanions.contains(itemId)
        await auth.equipSanctuaryItem(
          itemType: 'companion',
          itemId: 'sea_otter',
        );
        expect(
          auth.activeCompanion,
          isNull,
          reason:
              'Guest with 0 coins and unlockedCompanions=[] was allowed to equip locked sea_otter for free via equipSanctuaryItem!',
        );
      },
    );

    testWidgets(
      '1.6 Adversarial Toast Hit-Test: Active AppToast banner overlapping a visible lower button swallows real coordinate taps (missing IgnorePointer)',
      (tester) async {
        _configureViewport(tester, width: 390, height: 844);
        final auth = await _seedGuestAuth(credits: 50);
        addTearDown(auth.dispose);

        await tester.pumpWidget(
          _buildTestHost(auth: auth, child: const OceanSanctuaryScreen()),
        );
        await tester.pumpAndSettle();

        // Position Friendly Sea Turtle near the lower visible edge (alignment: 0.94 -> ~45px from bottom)
        final turtleBtn = _catalogActionButtonFor('Friendly Sea Turtle');
        await tester.scrollUntilVisible(
          turtleBtn,
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await Scrollable.ensureVisible(
          tester.element(turtleBtn),
          alignment: 0.94,
        );
        await tester.pumpAndSettle();

        // 1. User taps Aurora Arctic right above it -> triggers 3s AppToast at bottom: 24..70
        final arcticBtn = _catalogActionButtonFor('Aurora Arctic');
        await tester.tapAt(tester.getCenter(arcticBtn));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(auth.credits, 25);
        expect(find.text('Unlocked Aurora Arctic!'), findsOneWidget);

        // 2. Immediately user taps Friendly Sea Turtle button visible at the bottom of the viewport
        final turtleCenter = tester.getCenter(turtleBtn);
        await tester.tapAt(turtleCenter);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(seconds: 4));

        expect(
          auth.unlockedCompanions,
          contains('sea_turtle'),
          reason:
              'AppToast overlay lacks IgnorePointer and intercepted/swallowed real pixel tap at $turtleCenter on visible Friendly Sea Turtle button underneath the toast!',
        );
      },
    );
  });

  // =========================================================================
  // GROUP 2: MyTasksScreen — Quest History, States, Pull-to-Refresh & Pagination
  // =========================================================================
  group('2. MyTasksScreen — Empty, Populated, Pull-to-Refresh & Pagination', () {
    testWidgets(
      '2.1 Empty state (0 completed waves): renders illustration, copy, and stat tiles with zero overflow',
      (tester) async {
        _configureViewport(tester, width: 390, height: 844);
        final auth = await _seedGuestAuth(credits: 0, streak: 0);
        addTearDown(auth.dispose);

        await tester.pumpWidget(
          _buildTestHost(auth: auth, child: const MyTasksScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('My Tasks'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        expect(find.text('Day Streak'), findsOneWidget);
        expect(find.text('Fish Coins'), findsOneWidget);
        expect(find.text("TODAY'S WAVE"), findsOneWidget);
        expect(find.text('COMPLETED WAVES'), findsOneWidget);
        expect(find.byType(RedWhaleVectorIllustration), findsOneWidget);
        expect(find.text('Your wave log is waiting'), findsOneWidget);
        expect(
          find.text(
            'Hold the Red Whale on Home to complete your first mindful daily quest!',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '2.2 Populated state (Gentle Wave swap, reflection notes, pending offline sync, photo badge) + pull-to-refresh fling',
      (tester) async {
        _configureViewport(tester, width: 390, height: 844);
        final seededWaves = [
          const TaskSubmissionItem(
            taskId: 0,
            task: 'Call an old friend or family member for 10 minutes.',
            details: 'Talked to my sister over evening tea — felt grounded.',
            usedGentleSwap: false,
            hasImage: true,
            localDate: '2026-12-13',
            pendingOfflineSync: true,
          ),
          const TaskSubmissionItem(
            taskId: 1,
            task: 'Window sky & sound pause for 5 quiet minutes.',
            details: 'Listened to winter rain hitting the cedar leaves.',
            usedGentleSwap: true,
            hasImage: false,
            localDate: '2026-12-12',
            pendingOfflineSync: false,
          ),
          const TaskSubmissionItem(
            taskId: 2,
            task: 'Mindful kitchen tasting with warm peppermint tea.',
            details: '',
            usedGentleSwap: true,
            hasImage: false,
            localDate: '2026-12-11',
            pendingOfflineSync: true,
          ),
          const TaskSubmissionItem(
            taskId: 3,
            task: '15-minute breath sanctuary on a sunlit bench.',
            details: '',
            usedGentleSwap: false,
            hasImage: false,
            localDate: '2026-12-10',
            pendingOfflineSync: false,
          ),
        ];

        final auth = await _seedGuestAuth(
          credits: 12,
          streak: 4,
          maxStreak: 4,
          guestHistory: seededWaves,
        );
        addTearDown(auth.dispose);

        // Also record today's completion directly through auth API to verify live DONE state
        await auth.recordLocalOrOfflineCompletion(
          idempotencyKey: 'guest-wave-today-1',
          quest: auth.todayQuest,
          reflectionNote: 'Completed today right before opening My Tasks!',
          usedGentleSwap: true,
          gentleReason: 'low_energy',
          enqueueForServerSync: false,
        );

        await tester.pumpWidget(
          _buildTestHost(auth: auth, child: const MyTasksScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Completed Today'), findsOneWidget);

        // Scroll down to verify seeded past waves (with/without Gentle Wave, reflection quote, photo, pendingOfflineSync)
        await tester.scrollUntilVisible(
          find.text('Wave #1'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Wave #1'), findsOneWidget);
        expect(
          find.text('“Talked to my sister over evening tea — felt grounded.”'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.photo_outlined), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Wave #2 · 🌧️ Gentle Wave'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Wave #2 · 🌧️ Gentle Wave'), findsOneWidget);
        expect(
          find.text('“Listened to winter rain hitting the cedar leaves.”'),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.text('Wave #3 · 🌧️ Gentle Wave'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Wave #3 · 🌧️ Gentle Wave'), findsOneWidget);
        expect(find.byIcon(Icons.cloud_upload_outlined), findsWidgets);

        // Jump back to top and execute real pull-to-refresh fling gesture
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pumpAndSettle();

        expect(find.text('Completed Today'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '2.3 Authenticated Cursor Pagination: pixel-clicking "Load Older Waves" loads page 2 & checks Completed stat count consistency',
      (tester) async {
        _configureViewport(tester, width: 390, height: 844);
        SharedPreferences.setMockInitialValues({});

        final page1Submissions = List.generate(
          20,
          (i) => {
            'task_id': i,
            'task': 'Mindful Wave Quest item number ${i + 1}',
            'details': i.isEven ? 'Reflection note #$i' : '',
            'used_gentle_swap': i % 3 == 0,
            'has_image': i == 0,
            'local_date': '2026-12-${(30 - i).toString().padLeft(2, '0')}',
          },
        );
        final page2Submissions = List.generate(
          15,
          (i) => {
            'task_id': 20 + i,
            'task': 'Older Mindful Wave Quest item number ${21 + i}',
            'details': 'Archive reflection #${20 + i}',
            'used_gentle_swap': false,
            'has_image': false,
            'local_date': '2026-11-${(30 - i).toString().padLeft(2, '0')}',
          },
        );

        final requestedCursors = <String?>[];
        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = _QaHttpOverrides((method, uri, body) async {
          if (uri.path.endsWith('/submit/history')) {
            final cursor = uri.queryParameters['cursor'];
            requestedCursors.add(cursor);
            if (cursor == null) {
              return (
                statusCode: 200,
                body: jsonEncode({
                  'cur_task_id': 0,
                  'cur_task': 'Today active server quest text',
                  'cur_gentle_task': 'Today gentle server quest text',
                  'cur_task_status': 'DONE',
                  'cur_task_local_date': '2026-12-30',
                  'submissions': page1Submissions,
                  'next_cursor': 'cursor_after_20',
                  'has_more': true,
                }),
              );
            } else if (cursor == 'cursor_after_20') {
              return (
                statusCode: 200,
                body: jsonEncode({
                  'cur_task_id': 0,
                  'cur_task': 'Today active server quest text',
                  'cur_gentle_task': 'Today gentle server quest text',
                  'cur_task_status': 'DONE',
                  'cur_task_local_date': '2026-12-30',
                  'submissions': page2Submissions,
                  'next_cursor': null,
                  'has_more': false,
                }),
              );
            }
          }
          return (statusCode: 200, body: '{}');
        });
        addTearDown(() => HttpOverrides.global = prevOverrides);

        final auth = AuthProviderSignIn();
        addTearDown(auth.dispose);
        await auth.applyAuthenticatedUser(
          idToken: 'test-jwt-pagination',
          providerKind: 'email',
          userInfo: const UserModel(
            uid: 'u_paginated',
            fishCoins: 35,
            streak: 35,
            maxStreak: 35,
            curTaskId: 0,
            curTaskStatus: 'DONE',
          ),
        );

        await tester.pumpWidget(
          _buildTestHost(auth: auth, child: const MyTasksScreen()),
        );
        await tester.pumpAndSettle();

        expect(requestedCursors, [null]);
        // Read initial 'Completed' stat value before loading page 2
        final completedStatColumn = find.ancestor(
          of: find.text('Completed'),
          matching: find.byType(Column),
        );
        final beforeLoadMoreTexts = tester
            .widgetList<Text>(
              find.descendant(
                of: completedStatColumn,
                matching: find.byType(Text),
              ),
            )
            .map((t) => t.data)
            .toList();

        // Scroll to bottom and pixel-tap 'Load Older Waves'
        final loadMoreBtn = find.widgetWithText(
          OutlinedButton,
          'Load Older Waves',
        );
        await _scrollAndPixelTap(tester, loadMoreBtn);
        await tester.pumpAndSettle();

        expect(requestedCursors, [null, 'cursor_after_20']);
        expect(
          find.widgetWithText(OutlinedButton, 'Load Older Waves'),
          findsNothing,
        );

        // Scroll to the very bottom to verify wave #35 rendered
        await tester.scrollUntilVisible(
          find.text('Older Mindful Wave Quest item number 35'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.text('Older Mindful Wave Quest item number 35'),
          findsOneWidget,
        );

        // Scroll back to top and check if 'Completed' stat tile jumped from 20 -> 35!
        final scrollableState = tester.state<ScrollableState>(
          find.byType(Scrollable).first,
        );
        scrollableState.position.jumpTo(0);
        await tester.pumpAndSettle();

        final afterLoadMoreTexts = tester
            .widgetList<Text>(
              find.descendant(
                of: completedStatColumn,
                matching: find.byType(Text),
              ),
            )
            .map((t) => t.data)
            .toList();

        // Honest assertion: a user's total "Completed" stat count must NOT change
        // merely from scrolling/paginating older history!
        expect(
          beforeLoadMoreTexts.first,
          equals(afterLoadMoreTexts.first),
          reason:
              'MyTasksScreen Completed stat tile uses loaded page buffer length (_submissions.length) instead of total completed waves: displayed ${beforeLoadMoreTexts.first} on page 1 and jumped to ${afterLoadMoreTexts.first} after clicking Load Older Waves!',
        );
      },
    );

    testWidgets(
      '2.4 Adversarial Race Condition: Pull-to-refresh while Load Older Waves is in flight must NOT append stale page or duplicate waves',
      (tester) async {
        _configureViewport(tester, width: 390, height: 844);
        SharedPreferences.setMockInitialValues({});

        final page2Completer = Completer<void>();

        final prevOverrides = HttpOverrides.current;
        HttpOverrides.global = _QaHttpOverrides((method, uri, body) async {
          if (uri.path.endsWith('/submit/history')) {
            final cursor = uri.queryParameters['cursor'];
            if (cursor == null) {
              return (
                statusCode: 200,
                body: jsonEncode({
                  'cur_task_id': 0,
                  'cur_task': 'Today active server quest',
                  'cur_task_status': 'NOT_DONE',
                  'submissions': List.generate(
                    5,
                    (i) => {
                      'task_id': i,
                      'task': 'Page1 Wave #$i',
                      'details': '',
                      'local_date': '2026-12-2$i',
                    },
                  ),
                  'next_cursor': 'c2',
                  'has_more': true,
                }),
              );
            } else {
              await page2Completer.future;
              return (
                statusCode: 200,
                body: jsonEncode({
                  'cur_task_id': 0,
                  'cur_task': 'Today active server quest',
                  'cur_task_status': 'NOT_DONE',
                  'submissions': [
                    {
                      'task_id': 99,
                      'task': 'Stale Page2 Wave #99',
                      'details': '',
                      'local_date': '2026-11-01',
                    },
                  ],
                  'next_cursor': null,
                  'has_more': false,
                }),
              );
            }
          }
          return (statusCode: 200, body: '{}');
        });
        addTearDown(() => HttpOverrides.global = prevOverrides);

        final auth = AuthProviderSignIn();
        addTearDown(auth.dispose);
        await auth.applyAuthenticatedUser(
          idToken: 'test-jwt-race',
          providerKind: 'email',
          userInfo: const UserModel(
            uid: 'u_race',
            fishCoins: 5,
            streak: 5,
            maxStreak: 5,
            curTaskId: 0,
            curTaskStatus: 'NOT_DONE',
          ),
        );

        await tester.pumpWidget(
          _buildTestHost(auth: auth, child: const MyTasksScreen()),
        );
        await tester.pumpAndSettle();

        // 1. Tap 'Load Older Waves' -> enters in-flight wait on page2Completer
        final loadMoreBtn = find.widgetWithText(
          OutlinedButton,
          'Load Older Waves',
        );
        await _scrollAndPixelTap(tester, loadMoreBtn);

        // 2. Scroll to top and pull-to-refresh while _loadMore is still awaiting network!
        final scrollableState = tester.state<ScrollableState>(
          find.byType(Scrollable).first,
        );
        scrollableState.position.jumpTo(0);
        await tester.pump();
        await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // 3. Complete the stale in-flight _loadMore response AFTER _loadInitial refreshed page 1
        page2Completer.complete();
        await tester.pumpAndSettle();

        // After a fresh reload of Page 1 (which returned has_more: true, next_cursor: 'c2'),
        // the stale pre-refresh _loadMore MUST NOT clobber _hasMore=false or append page 2 unasked!
        final refreshedScrollState = tester.state<ScrollableState>(
          find.byType(Scrollable).first,
        );
        refreshedScrollState.position.jumpTo(
          refreshedScrollState.position.maxScrollExtent,
        );
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(OutlinedButton, 'Load Older Waves'),
          findsOneWidget,
          reason:
              'Stale in-flight _loadMore resolved after pull-to-refresh and overwrote _hasMore=false / _nextCursor=null on the freshly reloaded page 1!',
        );
      },
    );
  });

  // =========================================================================
  // GROUP 3: Extreme Font Scale & Viewport Stress (OceanSanctuary & MyTasks)
  // =========================================================================
  group('3. Extreme Font Scale & Viewport Stress (320x568, 1.55x, 2.0x, 800x360)', () {
    final oceanViewportMatrix = <({String label, double w, double h, double scale})>[
      (label: '320x568 small phone @ 1.0x', w: 320, h: 568, scale: 1.0),
      (label: '360x800 @ 1.55x font scale', w: 360, h: 800, scale: 1.55),
      (label: '360x800 @ 2.0x font scale', w: 360, h: 800, scale: 2.0),
      (label: '800x360 landscape @ 1.0x', w: 800, h: 360, scale: 1.0),
      (label: '800x360 landscape @ 2.0x', w: 800, h: 360, scale: 2.0),
      (label: '320x568 small phone @ 2.0x extreme', w: 320, h: 568, scale: 2.0),
    ];

    for (final spec in oceanViewportMatrix) {
      testWidgets(
        '3.A OceanSanctuaryScreen (locked & equipped states) — ${spec.label}',
        (tester) async {
          _configureViewport(tester, width: spec.w, height: spec.h);
          final auth = await _seedGuestAuth(
            credits: 150,
            buoyShields: 1,
            unlockedThemes: const ['classic_deep', 'sunlight_coral'],
            activeTheme: 'sunlight_coral',
            unlockedCompanions: const ['sea_turtle'],
            activeCompanion: 'sea_turtle',
          );
          addTearDown(auth.dispose);

          await tester.pumpWidget(
            _buildTestHost(
              auth: auth,
              textScale: spec.scale,
              child: const OceanSanctuaryScreen(),
            ),
          );
          await tester.pumpAndSettle();

          await _scrollTopToBottomCheckingExceptions(tester);
        },
      );
    }

    for (final spec in oceanViewportMatrix) {
      testWidgets(
        '3.B MyTasksScreen (Empty state) — ${spec.label}',
        (tester) async {
          _configureViewport(tester, width: spec.w, height: spec.h);
          final auth = await _seedGuestAuth(credits: 0, streak: 0);
          addTearDown(auth.dispose);

          await tester.pumpWidget(
            _buildTestHost(
              auth: auth,
              textScale: spec.scale,
              child: const MyTasksScreen(),
            ),
          );
          await tester.pumpAndSettle();

          await _scrollTopToBottomCheckingExceptions(tester);
        },
      );

      testWidgets(
        '3.C MyTasksScreen (Populated with Gentle Swap + Pending Sync + Photo + Reflection) — ${spec.label}',
        (tester) async {
          _configureViewport(tester, width: spec.w, height: spec.h);
          final auth = await _seedGuestAuth(
            credits: 145,
            streak: 28,
            maxStreak: 42,
            guestHistory: const [
              TaskSubmissionItem(
                taskId: 11,
                task:
                    'Window sky & sound pause: Sit comfortably by a window for 5 minutes with a warm drink and notice three subtle sounds.',
                details:
                    'Watched raindrops race down the windowpane with hot ginger tea while offline on a cabin weekend.',
                usedGentleSwap: true,
                hasImage: true,
                localDate: '2026-12-30',
                pendingOfflineSync: true,
              ),
              TaskSubmissionItem(
                taskId: 10,
                task: 'Gentle full-body stretch for 15 unhurried minutes.',
                details: '',
                usedGentleSwap: false,
                hasImage: false,
                localDate: '2026-12-29',
                pendingOfflineSync: false,
              ),
            ],
          );
          addTearDown(auth.dispose);

          await tester.pumpWidget(
            _buildTestHost(
              auth: auth,
              textScale: spec.scale,
              child: const MyTasksScreen(),
            ),
          );
          await tester.pumpAndSettle();

          await _scrollTopToBottomCheckingExceptions(tester);
        },
      );
    }
  });
}

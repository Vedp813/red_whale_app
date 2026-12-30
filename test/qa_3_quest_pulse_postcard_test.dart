import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:red_whale/data/local_quest_catalog.dart';
import 'package:red_whale/models/task_model.dart';
import 'package:red_whale/models/user_model.dart';
import 'package:red_whale/provider/auth_provider_signin.dart';
import 'package:red_whale/screens/home_screen.dart';
import 'package:red_whale/screens/my_tasks_screen.dart';
import 'package:red_whale/screens/task_screen.dart';
import 'package:red_whale/widgets/app_toast.dart';
import 'package:red_whale/widgets/polaroid_postcard_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Deterministic quest fixture with distinct Primary vs Gentle headlines & seed reflections.
final TaskModel _kTestQuest = LocalQuestCatalog.questForLocalDate(
  DateTime(2026, 1, 2),
);

/// Very long quest headline fixture (59-char title before `:`, within `_parseTaskCopy` <= 60 threshold).
const TaskModel _kLongHeadlineQuest = TaskModel(
  taskId: 33,
  questDate: '2026-12-30',
  task:
      'Twilight Horizon Breathwork & Unplugged Coastal Observation: Spend twenty quiet minutes outdoors watching shifting evening light across the skyline.',
  gentleTask:
      'Indoor Candlelight Sanctuary & Gentle Shoulder Release Flow: Dim bright overhead lights for fifteen peaceful minutes while breathing slowly.',
  globalWaveCount: 42,
  seedReflections: [
    'Watched twilight turn deep violet from the boardwalk without my phone.',
    'Dimmed the lamps indoors and felt my jaw unclench within two minutes.',
    'Slow coastal breathing reset my entire evening mood.',
  ],
);

Widget _buildTestHarness({
  required AuthProviderSignIn auth,
  required Widget home,
  Size size = const Size(460, 891),
  double fontScale = 1.0,
  EdgeInsets viewInsets = EdgeInsets.zero,
  bool disableAnimations = true,
}) {
  return ChangeNotifierProvider<AuthProviderSignIn>.value(
    value: auth,
    child: MaterialApp(
      builder: (context, child) {
        final base = MediaQuery.of(context);
        return MediaQuery(
          data: base.copyWith(
            size: size,
            viewInsets: viewInsets,
            textScaler: TextScaler.linear(fontScale),
            disableAnimations: disableAnimations,
          ),
          child: child!,
        );
      },
      home: home,
    ),
  );
}

void _configureViewport(
  WidgetTester tester,
  Size logicalSize, {
  double dpr = 3.0,
}) {
  tester.view.devicePixelRatio = dpr;
  tester.view.physicalSize = Size(
    logicalSize.width * dpr,
    logicalSize.height * dpr,
  );
}

/// Scrolls target into view if inside a Scrollable and taps its exact rendered pixel center.
Future<Offset> _scrollAndPixelTap(
  WidgetTester tester,
  Finder target, {
  bool settle = true,
}) async {
  expect(target, findsWidgets);
  final firstTarget = target.first;
  final scrollable = find.ancestor(
    of: firstTarget,
    matching: find.byType(Scrollable),
  );
  if (scrollable.evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(
      firstTarget,
      100,
      scrollable: scrollable.first,
    );
    await tester.pump();
  }
  final center = tester.getCenter(firstTarget);
  final viewSize = tester.view.physicalSize / tester.view.devicePixelRatio;
  expect(
    center.dx >= 0 &&
        center.dx <= viewSize.width &&
        center.dy >= 0 &&
        center.dy <= viewSize.height,
    isTrue,
    reason:
        'Target center $center must lie inside viewport $viewSize before pixel tap.',
  );
  await tester.tapAt(center);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return center;
}

/// Mock HttpOverrides to exercise real HTTP 200 idempotency & concurrency on `/submit/task`.
class _FakeSubmitHttpOverrides extends HttpOverrides {
  int submitCallCount = 0;
  final int initialCoins;
  final int initialStreak;

  _FakeSubmitHttpOverrides({
    required this.initialCoins,
    required this.initialStreak,
  });

  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _FakeHttpClient(this);
}

class _FakeHttpClient implements HttpClient {
  final _FakeSubmitHttpOverrides owner;
  _FakeHttpClient(this.owner);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return _FakeHttpClientRequest(owner, method, url);
  }

  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  final _FakeSubmitHttpOverrides owner;
  @override
  final String method;
  @override
  final Uri uri;
  final HttpHeaders _headers = _FakeHttpHeaders();

  _FakeHttpClientRequest(this.owner, this.method, this.uri);

  @override
  HttpHeaders get headers => _headers;

  @override
  void add(List<int> data) {}

  @override
  void write(Object? object) {}

  @override
  Future<HttpClientResponse> close() async {
    if (uri.path.endsWith('/submit/task')) {
      owner.submitCallCount += 1;
      final body = jsonEncode({
        'status': 'completed',
        'fish_coins': owner.initialCoins + owner.submitCallCount,
        'cur_streak': owner.initialStreak + 1,
        'max_streak': owner.initialStreak + 1,
        'cur_task_status': 'DONE',
        'global_wave_pulse': {
          'quest_date': '2026-01-02',
          'completed_count': 18,
          'reflections': [
            {
              'reflection_id': 'r1',
              'text': 'Calm ocean breeze today.',
              'ripples_count': 14,
            },
          ],
        },
      });
      return _FakeHttpClientResponse(200, utf8.encode(body));
    }
    if (uri.path.endsWith('/wave/pulse')) {
      final body = jsonEncode({
        'quest_date': '2026-01-02',
        'completed_count': 18,
        'reflections': [
          {
            'reflection_id': 'r1',
            'text': 'Calm ocean breeze today.',
            'ripples_count': 14,
          },
        ],
      });
      return _FakeHttpClientResponse(200, utf8.encode(body));
    }
    return _FakeHttpClientResponse(200, utf8.encode('{}'));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _FakeHttpClientResponse(this.statusCode, this._bytes);

  @override
  int get contentLength => _bytes.length;

  @override
  HttpHeaders get headers => _FakeHttpHeaders();

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => 'OK';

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

class _FakeHttpHeaders implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    AppToast.dismiss();
  });

  // ===========================================================================
  // 1. TOP-LEFT BACK CIRCLE BUTTON (NAVIGATION + WCAG TOUCH TARGET AUDIT)
  // ===========================================================================

  testWidgets(
    'QA-3.01a: Active Challenge — Top-left back circle button pixel-coordinate tap pops cleanly to HomeScreen',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(411, 891));
      addTearDown(tester.view.reset);

      final auth = AuthProviderSignIn();
      await auth.enterGuestMode();

      await tester.pumpWidget(
        _buildTestHarness(
          auth: auth,
          size: const Size(411, 891),
          home: const HomeScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await _scrollAndPixelTap(tester, find.text("Reveal Today's Quest"));
      expect(find.byType(DailyTaskScreen), findsOneWidget);

      final backIcon = find.byIcon(Icons.arrow_back_rounded);
      expect(backIcon, findsOneWidget);

      final backCenter = tester.getCenter(backIcon);
      await tester.tapAt(backCenter);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(DailyTaskScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Welcome, Explorer'), findsOneWidget);
    },
  );

  testWidgets(
    'QA-3.01b: Active Challenge — Top-left back circle button touch target meets 48x48dp WCAG/Material minimum',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(411, 891));
      addTearDown(tester.view.reset);

      final auth = AuthProviderSignIn();
      await auth.enterGuestMode();

      await tester.pumpWidget(
        _buildTestHarness(
          auth: auth,
          size: const Size(411, 891),
          home: DailyTaskScreen(task: _kTestQuest, token: ''),
        ),
      );
      await tester.pumpAndSettle();

      final backIcon = find.byIcon(Icons.arrow_back_rounded);
      final backInkWell = find
          .ancestor(of: backIcon, matching: find.byType(InkWell))
          .first;
      final backSize = tester.getSize(backInkWell);

      expect(
        backSize.width >= 48.0 && backSize.height >= 48.0,
        isTrue,
        reason:
            'Accessibility hit-target defect (lib/screens/task_screen.dart:1441-1456): '
            'Top-left back circle button InkWell rendered at $backSize (< 48x48dp minimum).',
      );
    },
  );

  // ===========================================================================
  // 2. GENTLE WAVE SWAP (ALL 3 REASONS, TOGGLE BACK, RE-SWAP & TOAST HIT-TEST)
  // ===========================================================================

  testWidgets(
    'QA-3.02a: Active Challenge — Gentle Wave Swap all 3 reasons, toggle back to primary quest, and re-swap via pixel coordinates',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(411, 891));
      addTearDown(tester.view.reset);

      final auth = AuthProviderSignIn();
      await auth.enterGuestMode();

      await tester.pumpWidget(
        _buildTestHarness(
          auth: auth,
          size: const Size(411, 891),
          home: DailyTaskScreen(task: _kTestQuest, token: ''),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('✨ DAILY QUEST #2'), findsOneWidget);
      expect(find.text('Unplugged nature walk'), findsOneWidget);

      const swapPromptText = '🌧️ Need a Gentle Wave? (1 free swap/day)';
      const swapActiveText = 'Gentle Wave active · Tap to switch back';
      const reasons = <String>[
        'Rainy or extreme weather',
        'Indoors, resting, or feeling unwell',
        'Low mobility or quiet indoor space',
      ];

      for (final reason in reasons) {
        await _scrollAndPixelTap(tester, find.text(swapPromptText));
        expect(
          find.text('🌧️ Gentle Wave Swap (1 Free / Day)'),
          findsOneWidget,
        );
        expect(find.text('Window sky & sound pause'), findsOneWidget);

        await _scrollAndPixelTap(tester, find.text(reason));
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 4));

        expect(find.text('🌧️ GENTLE WAVE #2'), findsOneWidget);
        expect(find.text('Window sky & sound pause'), findsOneWidget);
        expect(find.text(swapActiveText), findsOneWidget);

        // Tap again by pixel coordinate to toggle back to primary quest
        await _scrollAndPixelTap(tester, find.text(swapActiveText));
        await tester.pump(const Duration(seconds: 4));
        expect(find.text('✨ DAILY QUEST #2'), findsOneWidget);
        expect(find.text('Unplugged nature walk'), findsOneWidget);
      }

      // Re-swap one final time
      await _scrollAndPixelTap(tester, find.text(swapPromptText));
      await _scrollAndPixelTap(
        tester,
        find.text('Low mobility or quiet indoor space'),
      );
      await tester.pump(const Duration(seconds: 4));
      expect(find.text('🌧️ GENTLE WAVE #2'), findsOneWidget);
      expect(find.text('Window sky & sound pause'), findsOneWidget);
    },
  );

  testWidgets(
    'QA-3.02b: Hit-Test Interception Audit — Active 3s AppToast overlay after Gentle Wave Swap must NOT block tapping "Complete Wave & Claim +1 Fish Coin"',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(411, 891));
      addTearDown(tester.view.reset);

      final auth = AuthProviderSignIn();
      await auth.enterGuestMode();

      await tester.pumpWidget(
        _buildTestHarness(
          auth: auth,
          size: const Size(411, 891),
          home: DailyTaskScreen(task: _kLongHeadlineQuest, token: ''),
        ),
      );
      await tester.pumpAndSettle();

      // User swaps to Gentle Wave -> 3-second AppToast appears at bottom: 24, left: 18, right: 18
      await _scrollAndPixelTap(
        tester,
        find.text('🌧️ Need a Gentle Wave? (1 free swap/day)'),
      );
      await _scrollAndPixelTap(tester, find.text('Rainy or extreme weather'));

      // Within 500ms (while toast is still visible!), user scrolls to bottom CTA and taps its pixel center
      await tester.pump(const Duration(milliseconds: 500));
      final submitFinder = find.text('Complete Wave & Claim +1 Fish Coin');
      final scrollable = find
          .ancestor(of: submitFinder, matching: find.byType(Scrollable))
          .first;
      await tester.scrollUntilVisible(submitFinder, 120, scrollable: scrollable);
      await tester.pump();
      final submitCenter = tester.getCenter(submitFinder);
      await tester.tapAt(submitCenter);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 4));

      expect(
        auth.credits,
        1,
        reason:
            'Hit-test bug (lib/widgets/app_toast.dart:105-155): AppToast root OverlayEntry lacks IgnorePointer '
            'and sits directly over bottom CTAs (submit button center $submitCenter overlapped by AppToast at bottom:24), '
            'swallowing the user\'s pixel tap on "Complete Wave & Claim +1 Fish Coin" for 3 full seconds!',
      );
    },
  );

  // ===========================================================================
  // 3. REFLECTION TEXTFIELD & ANONYMOUS SHARE CHECKBOX
  // ===========================================================================

  testWidgets(
    'QA-3.03a: Active Challenge — Reflection TextField (empty, 180 chars, >200 chars maxLength, multiline \\n\\n\\n, emojis) & Anonymous Share checkbox pixel toggle',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(460, 891));
      addTearDown(tester.view.reset);

      final auth = AuthProviderSignIn();
      await auth.enterGuestMode();

      await tester.pumpWidget(
        _buildTestHarness(
          auth: auth,
          home: DailyTaskScreen(task: _kTestQuest, token: ''),
        ),
      );
      await tester.pumpAndSettle();

      final textFieldFinder = find.byType(TextField);
      await _scrollAndPixelTap(tester, textFieldFinder);

      // 1. Empty text
      await tester.enterText(textFieldFinder, '');
      await tester.pump();
      expect(tester.widget<TextField>(textFieldFinder).controller!.text, '');
      expect(find.text('0/180'), findsOneWidget);

      // 2. Exact 180 chars
      final exact180 = List.generate(18, (_) => '0123456789').join();
      await tester.enterText(textFieldFinder, exact180);
      await tester.pump();
      expect(
        tester.widget<TextField>(textFieldFinder).controller!.text.length,
        180,
      );
      expect(find.text('180/180'), findsOneWidget);

      // 3. >200 chars (245 chars) -> strictly capped at 180 chars
      await tester.enterText(textFieldFinder, 'A' * 245);
      await tester.pump();
      expect(
        tester.widget<TextField>(textFieldFinder).controller!.text.length,
        180,
      );
      expect(find.text('180/180'), findsOneWidget);

      // 4. Multiline text with \n\n\n
      const multilineNote = 'Morning tide rose.\n\n\nSeagulls drifted past.';
      await tester.enterText(textFieldFinder, multilineNote);
      await tester.pump();
      expect(
        tester.widget<TextField>(textFieldFinder).controller!.text,
        multilineNote,
      );

      // 5. Emojis & >200 emoji graphemes
      const emojiNote = '🌊🐋🧘‍♀️🌧️✨🍵🕊️ Mindful ocean breath 🪸🐚';
      await tester.enterText(textFieldFinder, emojiNote);
      await tester.pump();
      expect(
        tester.widget<TextField>(textFieldFinder).controller!.text,
        emojiNote,
      );

      await tester.enterText(textFieldFinder, List.filled(215, '🐋').join());
      await tester.pump();
      expect(
        tester
            .widget<TextField>(textFieldFinder)
            .controller!
            .text
            .characters
            .length,
        180,
      );

      // 6. Toggle "Share reflection anonymously to Global Wave Pulse" OFF and back ON via pixel tap
      final checkboxFinder = find.byType(CheckboxListTile);
      expect(tester.widget<CheckboxListTile>(checkboxFinder).value, isTrue);

      await _scrollAndPixelTap(tester, checkboxFinder);
      expect(tester.widget<CheckboxListTile>(checkboxFinder).value, isFalse);

      await _scrollAndPixelTap(tester, checkboxFinder);
      expect(tester.widget<CheckboxListTile>(checkboxFinder).value, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'QA-3.03b: Privacy Consent Audit — Unchecking "Share reflection anonymously to Global Wave Pulse" must persist share_anonymously=false in Guest merge payload',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(460, 891));
      addTearDown(tester.view.reset);

      final auth = AuthProviderSignIn();
      await auth.enterGuestMode();

      await tester.pumpWidget(
        _buildTestHarness(
          auth: auth,
          home: DailyTaskScreen(task: auth.todayQuest, token: ''),
        ),
      );
      await tester.pumpAndSettle();

      const privateNote = 'Private journal reflection — opted out of public pulse.';
      await _scrollAndPixelTap(tester, find.byType(TextField));
      await tester.enterText(find.byType(TextField), privateNote);
      await tester.pump();

      // Uncheck anonymous sharing
      final checkboxFinder = find.byType(CheckboxListTile);
      await _scrollAndPixelTap(tester, checkboxFinder);
      expect(tester.widget<CheckboxListTile>(checkboxFinder).value, isFalse);

      // Submit as Guest
      await _scrollAndPixelTap(
        tester,
        find.text('Complete Wave & Claim +1 Fish Coin'),
      );
      await tester.pump(const Duration(seconds: 4));

      final mergePayload = auth.buildPendingGuestMergePayload();
      expect(mergePayload, isNotNull);
      expect(mergePayload!['reflection_note'], privateNote);
      expect(
        mergePayload['share_anonymously'],
        isFalse,
        reason:
            'Privacy bug (lib/provider/auth_provider_signin.dart:291-301, 530-535): '
            'User unchecked "Share reflection anonymously to Global Wave Pulse", '
            'but Guest merge payload dropped share_anonymously=false: $mergePayload',
      );
    },
  );

  // ===========================================================================
  // 4. ON-SCREEN KEYBOARD OPEN (viewInsets.bottom: 320)
  // ===========================================================================

  testWidgets(
    'QA-3.04a: Active Challenge — On-screen keyboard open (viewInsets.bottom: 320) on tall phone (460x891) allows typing, scrolling & completing wave',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(460, 891));
      addTearDown(tester.view.reset);

      final auth = AuthProviderSignIn();
      await auth.enterGuestMode();

      await tester.pumpWidget(
        _buildTestHarness(
          auth: auth,
          size: const Size(460, 891),
          viewInsets: const EdgeInsets.only(bottom: 320),
          home: DailyTaskScreen(task: _kTestQuest, token: ''),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await _scrollAndPixelTap(tester, find.byType(TextField));
      await tester.enterText(
        find.byType(TextField),
        'Typed while 320px keyboard inset is active.',
      );
      await tester.pump();

      await _scrollAndPixelTap(
        tester,
        find.text('Complete Wave & Claim +1 Fish Coin'),
      );
      expect(tester.takeException(), isNull);
      expect(auth.credits, 1);
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets(
    'QA-3.04b: Active Challenge — On-screen keyboard open (viewInsets.bottom: 320) on standard 375x667 portrait phone must NOT flip to 2-column landscape or overflow',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(375, 667));
      addTearDown(tester.view.reset);

      final auth = AuthProviderSignIn();
      await auth.enterGuestMode();

      await tester.pumpWidget(
        _buildTestHarness(
          auth: auth,
          size: const Size(375, 667),
          viewInsets: const EdgeInsets.only(bottom: 320),
          home: DailyTaskScreen(task: _kTestQuest, token: ''),
        ),
      );
      await tester.pumpAndSettle();

      final layoutError = tester.takeException();
      final tfWidth = tester.getSize(find.byType(TextField)).width;

      expect(
        layoutError,
        isNull,
        reason:
            'Keyboard layout bug (lib/screens/task_screen.dart:898-901): '
            '320px keyboard on 375x667 shrunk Expanded height below 375px, triggering twoCol=true '
            '(TextField width crushed to ${tfWidth.toStringAsFixed(1)}px) and throwing: $layoutError',
      );
      expect(tfWidth >= 240.0, isTrue);
    },
  );

  // ===========================================================================
  // 5. RAPID DOUBLE-TAP IDEMPOTENCY (+1 FISH COIN, NEVER +2)
  // ===========================================================================

  testWidgets(
    'QA-3.05: Active Challenge — Rapid double-tap on "Complete Wave & Claim +1 Fish Coin" awards strictly +1 Fish Coin (Guest & Authenticated)',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(460, 891));
      addTearDown(tester.view.reset);

      // Part A: Guest Mode rapid same-frame + next-frame triple tap
      final guestAuth = AuthProviderSignIn();
      await guestAuth.enterGuestMode();

      await tester.pumpWidget(
        _buildTestHarness(
          auth: guestAuth,
          home: DailyTaskScreen(task: _kTestQuest, token: ''),
        ),
      );
      await tester.pumpAndSettle();

      final submitFinder = find.text('Complete Wave & Claim +1 Fish Coin');
      final scrollable = find
          .ancestor(of: submitFinder, matching: find.byType(Scrollable))
          .first;
      await tester.scrollUntilVisible(submitFinder, 100, scrollable: scrollable);
      await tester.pump();

      final submitCenter = tester.getCenter(submitFinder);
      await tester.tapAt(submitCenter);
      await tester.tapAt(submitCenter);
      await tester.pump(const Duration(milliseconds: 8));
      await tester.tapAt(submitCenter);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(guestAuth.credits, 1, reason: 'Guest must receive strictly +1 Fish Coin');
      expect(guestAuth.streak, 1);
      await tester.pump(const Duration(seconds: 4));

      // Part B: Authenticated User rapid double-tap against HTTP 200 /submit/task
      final prevOverrides = HttpOverrides.current;
      final fakeHttp = _FakeSubmitHttpOverrides(
        initialCoins: 10,
        initialStreak: 4,
      );
      HttpOverrides.global = fakeHttp;
      addTearDown(() => HttpOverrides.global = prevOverrides);

      final authed = AuthProviderSignIn();
      await authed.applyAuthenticatedUser(
        idToken: 'qa-jwt-token',
        providerKind: 'email',
        userInfo: const UserModel(
          uid: 'qa-user-001',
          email: 'qa@redwhale.app',
          displayName: 'QA Diver',
          fishCoins: 10,
          streak: 4,
          maxStreak: 4,
          curTaskId: 1,
          curTaskStatus: 'NOT_DONE',
        ),
      );

      await tester.pumpWidget(
        _buildTestHarness(
          auth: authed,
          home: DailyTaskScreen(
            key: UniqueKey(),
            task: _kTestQuest,
            token: 'qa-jwt-token',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final authedSubmitFinder = find.text('Complete Wave & Claim +1 Fish Coin');
      final authedScrollable = find
          .ancestor(of: authedSubmitFinder, matching: find.byType(Scrollable))
          .first;
      await tester.scrollUntilVisible(
        authedSubmitFinder,
        100,
        scrollable: authedScrollable,
      );
      await tester.pump();

      final authedCenter = tester.getCenter(authedSubmitFinder);
      await tester.tapAt(authedCenter);
      await tester.tapAt(authedCenter);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(fakeHttp.submitCallCount <= 1, isTrue);
      expect(
        authed.credits,
        11,
        reason: 'Authenticated user must receive strictly +1 Fish Coin (10 -> 11)',
      );
      await tester.pump(const Duration(seconds: 4));
    },
  );

  // ===========================================================================
  // 6. COMPLETED VIEW — SILENT RIPPLE DOUBLE-TAP & REPORT ALL 3 REFLECTIONS
  // ===========================================================================

  testWidgets(
    'QA-3.06: Completed Celebration — Global Wave Pulse "👋 Silent Ripple" double-tap increments strictly once & "Report" on all 3 reflections handles 0 remaining with zero crash',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(460, 891));
      addTearDown(tester.view.reset);

      final auth = AuthProviderSignIn();
      await auth.enterGuestMode();

      await tester.pumpWidget(
        _buildTestHarness(
          auth: auth,
          home: DailyTaskScreen(task: _kTestQuest, token: ''),
        ),
      );
      await tester.pumpAndSettle();

      await _scrollAndPixelTap(
        tester,
        find.text('Complete Wave & Claim +1 Fish Coin'),
      );
      expect(tester.takeException(), isNull);

      for (final count in [14, 19, 24]) {
        final beforeLabel = '👋 Silent Ripple · $count';
        final afterLabel = '👋 Silent Ripple · ${count + 1}';
        final doubleIncrementLabel = '👋 Silent Ripple · ${count + 2}';

        expect(find.text(beforeLabel), findsOneWidget);

        // First pixel tap increments by +1
        await _scrollAndPixelTap(tester, find.text(beforeLabel));
        expect(find.text(afterLabel), findsOneWidget);

        // Second pixel tap on the same reflection must NOT increment again
        await _scrollAndPixelTap(tester, find.text(afterLabel));
        expect(find.text(afterLabel), findsOneWidget);
        expect(find.text(doubleIncrementLabel), findsNothing);
      }

      // Report ALL 3 reflections by pixel coordinate ( expiring toast so bottom hit targets stay clear )
      for (int remaining = 3; remaining >= 1; remaining--) {
        expect(find.text('Report'), findsNWidgets(remaining));
        await _scrollAndPixelTap(tester, find.text('Report'));
        await tester.pump(const Duration(seconds: 4));
        expect(tester.takeException(), isNull);
      }

      expect(find.text('Report'), findsNothing);
      expect(find.textContaining('Silent Ripple'), findsNothing);
      expect(
        find.textContaining('mindful explorers rode today\'s wave'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  // ===========================================================================
  // 7. STATE PERSISTENCE ON RE-ENTERING DailyTaskScreen FROM HomeScreen
  // ===========================================================================

  testWidgets(
    'QA-3.07: Completed Celebration — Re-entering DailyTaskScreen from HomeScreen preserves Gentle Wave Swap, Reflection Note & Polaroid Headline',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(460, 891));
      addTearDown(tester.view.reset);

      final auth = AuthProviderSignIn();
      await auth.enterGuestMode();

      await tester.pumpWidget(
        _buildTestHarness(auth: auth, home: const HomeScreen()),
      );
      await tester.pumpAndSettle();

      final todayQuest = auth.todayQuest;
      final primaryHeadline = todayQuest.task.split(':').first.trim();
      final gentleHeadline = todayQuest.gentleTask.split(':').first.trim();
      expect(primaryHeadline, isNot(equals(gentleHeadline)));

      // 1. Dive into DailyTaskScreen
      await _scrollAndPixelTap(tester, find.text("Reveal Today's Quest"));

      // 2. Activate Gentle Wave swap
      await _scrollAndPixelTap(
        tester,
        find.text('🌧️ Need a Gentle Wave? (1 free swap/day)'),
      );
      await _scrollAndPixelTap(tester, find.text('Rainy or extreme weather'));
      await tester.pump(const Duration(seconds: 4));
      expect(find.text(gentleHeadline), findsOneWidget);

      // 3. Enter reflection note & complete wave
      const completedNote =
          'Sipped warm ginger tea indoors listening to raindrops.';
      await _scrollAndPixelTap(tester, find.byType(TextField));
      await tester.enterText(find.byType(TextField), completedNote);
      await tester.pump();

      await _scrollAndPixelTap(
        tester,
        find.text('Complete Wave & Claim +1 Fish Coin'),
      );
      await tester.pump(const Duration(seconds: 4));

      // 4. Verify Polaroid Postcard immediately after completion
      await _scrollAndPixelTap(
        tester,
        find.text('Share Polaroid Wave Postcard (1:1 & Story)'),
      );
      await _scrollAndPixelTap(tester, find.text('9:16 Story'));
      expect(find.text(gentleHeadline), findsOneWidget);
      expect(find.text('🌧️ Gentle Wave'), findsOneWidget);
      expect(find.text('“$completedNote”'), findsOneWidget);

      // Dismiss Polaroid modal
      await tester.tapAt(const Offset(20, 10));
      await tester.pumpAndSettle();

      // 5. Leave DailyTaskScreen via "Back to Ocean" -> HomeScreen
      await _scrollAndPixelTap(tester, find.text('Back to Ocean'));
      expect(find.byType(HomeScreen), findsOneWidget);

      // 6. Re-enter DailyTaskScreen from HomeScreen
      await _scrollAndPixelTap(
        tester,
        find.text('View Wave Pulse & Polaroid Postcard'),
      );
      expect(find.byType(DailyTaskScreen), findsOneWidget);

      // 7. Re-open Polaroid Postcard -> 9:16 Story
      await _scrollAndPixelTap(
        tester,
        find.text('Share Polaroid Wave Postcard (1:1 & Story)'),
      );
      await _scrollAndPixelTap(tester, find.text('9:16 Story'));

      expect(
        find.text(gentleHeadline),
        findsOneWidget,
        reason:
            'State loss bug (lib/screens/task_screen.dart:49, 63-76): Re-entering DailyTaskScreen reset _usedGentleSwap=false, '
            'rendering primary headline "$primaryHeadline" instead of completed Gentle Wave "$gentleHeadline"!',
      );
      expect(
        find.text('🌧️ Gentle Wave'),
        findsOneWidget,
        reason:
            'State loss bug: "🌧️ Gentle Wave" badge vanished on re-entering DailyTaskScreen!',
      );
      expect(
        find.text('“$completedNote”'),
        findsOneWidget,
        reason:
            'State loss bug: _noteCtrl reset to empty on re-entering DailyTaskScreen, wiping reflection from 9:16 Story postcard!',
      );
    },
  );

  // ===========================================================================
  // 8. POLAROID POSTCARD (1:1 & 9:16 STORY CHIP PIXEL TAPS + LONG COPY)
  // ===========================================================================

  testWidgets(
    'QA-3.08: Polaroid Wave Postcard — Pixel-tap 9:16 Story & 1:1 Postcard chips with very long quest headline + 180-char reflection & multiline \\n\\n\\n check',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(460, 891));
      addTearDown(tester.view.reset);

      final auth = AuthProviderSignIn();
      await auth.enterGuestMode();

      final reflection180 =
          'Watched soft amber candlelight shimmer across quiet raindrops while taking twenty slow ocean breaths — zero screens, zero rush, pure coastal stillness and deep evening gratitude!!'
              .padRight(180, '!');
      expect(reflection180.length, 180);

      await tester.pumpWidget(
        _buildTestHarness(
          auth: auth,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => showPolaroidPostcardSheet(
                    ctx,
                    questHeadline:
                        'Indoor Candlelight Sanctuary & Gentle Shoulder Release Flow',
                    questDate: '2026-12-30',
                    streakDays: 1,
                    activeThemeId: 'classic_deep',
                    reflectionNote: reflection180,
                    usedGentleSwap: true,
                  ),
                  child: const Text(
                    'Share Polaroid Wave Postcard (1:1 & Story)',
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open Polaroid Postcard modal by pixel coordinate
      await _scrollAndPixelTap(
        tester,
        find.text('Share Polaroid Wave Postcard (1:1 & Story)'),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Polaroid Wave Postcard'), findsOneWidget);

      final postcardTitle = find.text(
        'Indoor Candlelight Sanctuary & Gentle Shoulder Release Flow',
      );
      expect(postcardTitle, findsOneWidget);

      final boundary1x1 = find
          .ancestor(of: postcardTitle, matching: find.byType(RepaintBoundary))
          .first;
      expect(tester.getSize(boundary1x1), const Size(292, 292));
      expect(find.text('“$reflection180”'), findsNothing);

      // Pixel-tap "9:16 Story" chip -> checks canvas resize (248x440) and bottom Row overflow!
      await _scrollAndPixelTap(tester, find.text('9:16 Story'));
      final storyOverflowErr = tester.takeException();
      final boundary9x16 = find
          .ancestor(of: postcardTitle, matching: find.byType(RepaintBoundary))
          .first;
      expect(tester.getSize(boundary9x16), const Size(248, 440));
      expect(find.text('“$reflection180”'), findsOneWidget);
      expect(find.text('🌧️ Gentle Wave'), findsOneWidget);
      expect(find.text('RED WHALE'), findsOneWidget);

      // Pixel-tap "1:1 Postcard" chip to toggle back
      await _scrollAndPixelTap(tester, find.text('1:1 Postcard'));
      expect(tester.getSize(boundary1x1), const Size(292, 292));
      expect(find.text('“$reflection180”'), findsNothing);

      // Dismiss first sheet and verify multiline \n\n\n truncation behavior in 9:16 Story
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      const multilineShortNote = 'First breath.\n\n\nSecond exhale.';
      await tester.pumpWidget(
        _buildTestHarness(
          auth: auth,
          home: Scaffold(
            key: const ValueKey('multiline_polaroid_host'),
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => showPolaroidPostcardSheet(
                    ctx,
                    questHeadline: 'Window sky & sound pause',
                    questDate: '2026-12-30',
                    streakDays: 1,
                    activeThemeId: 'classic_deep',
                    reflectionNote: multilineShortNote,
                    usedGentleSwap: false,
                  ),
                  child: const Text('Open Multiline Postcard'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _scrollAndPixelTap(tester, find.text('Open Multiline Postcard'));
      await _scrollAndPixelTap(tester, find.text('9:16 Story'));
      while (tester.takeException() != null) {}

      final quoteFinder = find.text('“$multilineShortNote”');
      expect(quoteFinder, findsOneWidget);
      final quoteRender = tester.renderObject(quoteFinder);
      final exceedsMaxLines = (quoteRender as dynamic).didExceedMaxLines == true;

      expect(
        storyOverflowErr,
        isNull,
        reason:
            'Polaroid 9:16 Story bottom metadata Row (questDate + RED WHALE) overflowed 188px width '
            '(lib/widgets/polaroid_postcard_sheet.dart:456): $storyOverflowErr '
            '(also multiline \\n\\n\\n 30-char note exceeded maxLines:2 = $exceedsMaxLines, hiding second line & closing quote!)',
      );
    },
  );

  // ===========================================================================
  // 9. VIEWPORT & FONT-SCALE STRESS TESTS (320x568, 411x891, 800x360 @ 1.55x/2.0x)
  // ===========================================================================

  testWidgets(
    'QA-3.09a: Polaroid Postcard on Compact 320x568 @ 1.0x — 1:1 Postcard must preserve square 1:1 aspect ratio & zero overflow',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(320, 568));
      addTearDown(tester.view.reset);

      final auth = AuthProviderSignIn();
      await auth.enterGuestMode();

      await tester.pumpWidget(
        _buildTestHarness(
          auth: auth,
          size: const Size(320, 568),
          fontScale: 1.0,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => showPolaroidPostcardSheet(
                    ctx,
                    questHeadline:
                        'Indoor Candlelight Sanctuary & Gentle Shoulder Release Flow',
                    questDate: '2026-12-30',
                    streakDays: 1,
                    activeThemeId: 'classic_deep',
                    reflectionNote: 'A' * 180,
                    usedGentleSwap: true,
                  ),
                  child: const Text('Open Postcard'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _scrollAndPixelTap(tester, find.text('Open Postcard'));
      final openErr = tester.takeException();

      final postcardTitle = find.text(
        'Indoor Candlelight Sanctuary & Gentle Shoulder Release Flow',
      );
      final boundary = find
          .ancestor(of: postcardTitle, matching: find.byType(RepaintBoundary))
          .first;
      final renderedSize = tester.getSize(boundary);
      while (tester.takeException() != null) {}

      final defects = <String>[];
      if ((renderedSize.width - renderedSize.height).abs() >= 0.5) {
        defects.add(
          '1:1 Postcard aspect-ratio distortion on 320x568: RepaintBoundary rendered at $renderedSize '
          '(not 1:1 square! 264x292 exports a non-square 660x730 PNG due to modal horizontal margin+padding = 56px).',
        );
      }
      if (openErr != null) {
        defects.add('Layout overflow on 320x568 @ 1.0x: $openErr');
      }

      expect(defects, isEmpty, reason: defects.join('\n'));
    },
  );

  testWidgets(
    'QA-3.09b: Polaroid Postcard (1:1 & 9:16 Story) @ 1.55x & 2.0x Font Scale on 320x568 & 800x360 Landscape — zero overflow, on-screen chips & zero badge collision',
    (WidgetTester tester) async {
      final reflection180 =
          'Extreme accessibility text scaling stress test with 180-character mindful reflection and very long quest headline inside 1:1 Postcard and 9:16 Story formats!'
              .padRight(180, '!');

      final failures = <String>[];

      for (final viewport in <Size>[const Size(320, 568), const Size(800, 360)]) {
        for (final scale in <double>[1.55, 2.0]) {
          _configureViewport(tester, viewport);
          final auth = AuthProviderSignIn();
          await auth.enterGuestMode();

          await tester.pumpWidget(
            _buildTestHarness(
              auth: auth,
              size: viewport,
              fontScale: scale,
              home: Scaffold(
                key: ValueKey('polaroid_${viewport}_$scale'),
                body: Builder(
                  builder: (ctx) => Center(
                    child: ElevatedButton(
                      onPressed: () => showPolaroidPostcardSheet(
                        ctx,
                        questHeadline:
                            'Indoor Candlelight Sanctuary & Gentle Shoulder Release Flow',
                        questDate: '2026-12-30',
                        streakDays: 12,
                        activeThemeId: 'classic_deep',
                        reflectionNote: reflection180,
                        usedGentleSwap: true,
                      ),
                      child: const Text('Open Postcard'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await _scrollAndPixelTap(tester, find.text('Open Postcard'));
          Object? err1x1 = tester.takeException();
          if (err1x1 != null) {
            failures.add(
              'Polaroid 1:1 @ $viewport ${scale}x overflowed: $err1x1',
            );
          }

          // Check badge overlap in 1:1 mode
          if (find.text('🔥 Day 12').evaluate().isNotEmpty &&
              find.text('🌧️ Gentle Wave').evaluate().isNotEmpty) {
            final r1 = tester.getRect(find.text('🔥 Day 12'));
            final r2 = tester.getRect(find.text('🌧️ Gentle Wave'));
            if (r1.overlaps(r2)) {
              failures.add(
                'Polaroid 1:1 @ $viewport ${scale}x badge collision: "🔥 Day 12" ($r1) overlaps "🌧️ Gentle Wave" ($r2)',
              );
            }
          }

          // Attempt to scroll & pixel-tap "9:16 Story" chip
          final storyChip = find.text('9:16 Story');
          final chipScrollable = find.ancestor(
            of: storyChip.first,
            matching: find.byType(Scrollable),
          );
          if (chipScrollable.evaluate().isNotEmpty) {
            await tester.scrollUntilVisible(
              storyChip.first,
              80,
              scrollable: chipScrollable.first,
            );
            await tester.pump();
          }
          final chipCenter = tester.getCenter(storyChip.first);
          if (chipCenter.dx < 0 ||
              chipCenter.dx > viewport.width ||
              chipCenter.dy < 0 ||
              chipCenter.dy > viewport.height) {
            failures.add(
              'Polaroid @ $viewport ${scale}x UNCLICKABLE OFF-SCREEN CHIP: "9:16 Story" center is at $chipCenter outside viewport $viewport!',
            );
          } else {
            await tester.tapAt(chipCenter);
            await tester.pumpAndSettle();
            Object? err9x16 = tester.takeException();
            if (err9x16 != null) {
              failures.add(
                'Polaroid 9:16 Story @ $viewport ${scale}x overflowed: $err9x16',
              );
            }

            if (find.text('🔥 Day 12').evaluate().isNotEmpty &&
                find.text('🌧️ Gentle Wave').evaluate().isNotEmpty) {
              final r1 = tester.getRect(find.text('🔥 Day 12'));
              final r2 = tester.getRect(find.text('🌧️ Gentle Wave'));
              if (r1.overlaps(r2)) {
                failures.add(
                  'Polaroid 9:16 Story @ $viewport ${scale}x badge collision: "🔥 Day 12" ($r1) overlaps "🌧️ Gentle Wave" ($r2)',
                );
              }
            }
          }

          // Close modal
          await tester.tapAt(const Offset(5, 5));
          await tester.pumpAndSettle();
          while (tester.takeException() != null) {}
        }
      }

      addTearDown(tester.view.reset);
      expect(
        failures,
        isEmpty,
        reason:
            'Polaroid Postcard font-scale & viewport defects:\n${failures.join('\n')}',
      );
    },
  );

  testWidgets(
    'QA-3.09c: DailyTaskScreen (Active & Completed Global Wave Pulse) @ 1.0x, 1.55x & 2.0x on 411x891, 320x568 & 800x360 Landscape — overflow audit',
    (WidgetTester tester) async {
      final failures = <String>[];

      for (final viewport in <Size>[
        const Size(411, 891),
        const Size(320, 568),
        const Size(800, 360),
      ]) {
        for (final scale in <double>[1.0, 1.55, 2.0]) {
          _configureViewport(tester, viewport);
          final auth = AuthProviderSignIn();
          await auth.enterGuestMode();

          // 1. Active Challenge View
          await tester.pumpWidget(
            _buildTestHarness(
              auth: auth,
              size: viewport,
              fontScale: scale,
              home: DailyTaskScreen(
                key: ValueKey('active_${viewport}_$scale'),
                task: _kLongHeadlineQuest,
                token: '',
              ),
            ),
          );
          await tester.pumpAndSettle();
          final activeErr = tester.takeException();
          if (activeErr != null) {
            failures.add(
              'Active DailyTaskScreen @ $viewport ${scale}x: $activeErr',
            );
          }

          // 2. Completed Celebration View (Global Wave Pulse + CTAs)
          await tester.pumpWidget(
            _buildTestHarness(
              auth: auth,
              size: viewport,
              fontScale: scale,
              home: DailyTaskScreen(
                key: ValueKey('done_${viewport}_$scale'),
                task: _kLongHeadlineQuest,
                token: '',
                alreadyCompletedToday: true,
              ),
            ),
          );
          await tester.pumpAndSettle();
          final doneErr = tester.takeException();
          if (doneErr != null) {
            failures.add(
              'Completed DailyTaskScreen @ $viewport ${scale}x: $doneErr',
            );
          }
          while (tester.takeException() != null) {}
        }
      }

      addTearDown(tester.view.reset);
      expect(
        failures,
        isEmpty,
        reason: 'DailyTaskScreen responsive layout defects:\n${failures.join('\n')}',
      );
    },
  );

  // ===========================================================================
  // 10. GUEST CONVERSION CTAs, QUEST HISTORY & BACK TO OCEAN PIXEL CLICKS
  // ===========================================================================

  testWidgets(
    'QA-3.10: Completed Celebration — "Continue with Google", "Save with Email", "Quest History", and "Back to Ocean" pixel clicks',
    (WidgetTester tester) async {
      _configureViewport(tester, const Size(540, 891));
      addTearDown(tester.view.reset);

      final auth = AuthProviderSignIn();
      await auth.enterGuestMode();

      await tester.pumpWidget(
        _buildTestHarness(
          auth: auth,
          size: const Size(540, 891),
          home: const HomeScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Dive into DailyTaskScreen & complete wave as Guest (expiring swap toast)
      await _scrollAndPixelTap(tester, find.text("Reveal Today's Quest"));
      await _scrollAndPixelTap(
        tester,
        find.text('🌧️ Need a Gentle Wave? (1 free swap/day)'),
      );
      await _scrollAndPixelTap(
        tester,
        find.text('Indoors, resting, or feeling unwell'),
      );
      await tester.pump(const Duration(seconds: 4));

      await _scrollAndPixelTap(tester, find.byType(TextField));
      await tester.enterText(
        find.byType(TextField),
        'Warm tea and quiet breath indoors.',
      );
      await tester.pump();

      await _scrollAndPixelTap(
        tester,
        find.text('Complete Wave & Claim +1 Fish Coin'),
      );
      await tester.pump(const Duration(seconds: 4));

      // 1. Verify Guest conversion card & pixel-tap "Continue with Google"
      expect(
        find.text('Save Your Streak & Fish Coin Forever'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Back up your 1-day streak & 1 Fish Coin in 1 tap so you never lose them.',
        ),
        findsOneWidget,
      );

      await _scrollAndPixelTap(
        tester,
        find.text('Continue with Google'),
        settle: false,
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 4));
      expect(tester.takeException(), isNull);

      // 2. Pixel-tap "Save with Email" -> opens EmailAuthSheet in Register + Merge mode
      await _scrollAndPixelTap(tester, find.text('Save with Email'));
      expect(find.text('Create Email Account'), findsOneWidget);
      expect(
        find.text(
          'Your 1-day streak & 1 Fish Coin will merge automatically!',
        ),
        findsOneWidget,
      );
      expect(find.text('Create Account & Sync'), findsOneWidget);

      // Dismiss EmailAuthSheet
      await tester.tapAt(const Offset(20, 15));
      await tester.pumpAndSettle();
      expect(find.text('Create Email Account'), findsNothing);

      // 3. Pixel-tap "Back to Ocean" -> returns to HomeScreen
      await _scrollAndPixelTap(tester, find.text('Back to Ocean'));
      expect(find.byType(DailyTaskScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.textContaining('All Set Today'), findsOneWidget);

      // 4. Re-open DailyTaskScreen & pixel-tap "Quest History" -> navigates to MyTasksScreen
      await _scrollAndPixelTap(
        tester,
        find.text('View Wave Pulse & Polaroid Postcard'),
      );
      expect(find.byType(DailyTaskScreen), findsOneWidget);

      await _scrollAndPixelTap(tester, find.text('Quest History'));
      expect(tester.takeException(), isNull);
      expect(find.byType(MyTasksScreen), findsOneWidget);
      expect(find.text('My Tasks'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
      expect(
        find.text('“Warm tea and quiet breath indoors.”'),
        findsOneWidget,
      );
      expect(find.textContaining('🌧️ Gentle Wave'), findsOneWidget);
    },
  );
}

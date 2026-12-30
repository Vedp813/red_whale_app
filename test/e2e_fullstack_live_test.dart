import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:red_whale/main.dart';
import 'package:red_whale/provider/auth_provider_signin.dart';
import 'package:red_whale/screens/home_screen.dart';
import 'package:red_whale/screens/login_screen.dart';
import 'package:red_whale/screens/my_tasks_screen.dart';
import 'package:red_whale/screens/ocean_sanctuary_screen.dart';
import 'package:red_whale/screens/task_screen.dart';
import 'package:red_whale/services/api_service.dart';
import 'package:red_whale/services/connectivity_helper.dart';
import 'package:red_whale/services/media_compressor.dart';
import 'package:red_whale/services/offline_submission_queue.dart';
import 'package:red_whale/widgets/app_toast.dart';
import 'package:red_whale/widgets/vector_whale_art.dart';

/// Builds a valid JPEG containing APP0 JFIF, APP1 EXIF GPS metadata, SOF0, SOS entropy, and EOI.
Uint8List _buildCameraJpegWithExifGps() {
  final jfifPayload = <int>[
    ...ascii.encode('JFIF'),
    0x00,
    0x01,
    0x02,
    0x00,
    0x00,
    0x01,
    0x00,
    0x01,
    0x00,
    0x00,
  ];
  final exifPayload = <int>[
    ...ascii.encode('Exif'),
    0x00,
    0x00,
    ...ascii.encode('GPS:37.7749N,122.4194W;HOME_SECRET_LOCATION'),
  ];
  final sofPayload = <int>[0x08, 0x00, 0x01, 0x00, 0x01, 0x01, 0x01, 0x11, 0x00];
  final sosHeader = <int>[0x01, 0x01, 0x00, 0x00, 0x3F, 0x00];
  final entropy = <int>[0x12, 0x34, 0xFF, 0x00, 0x56, 0x78];

  List<int> segment(int markerLow, List<int> payload) {
    final len = payload.length + 2;
    return [0xFF, markerLow, (len >> 8) & 0xFF, len & 0xFF, ...payload];
  }

  return Uint8List.fromList([
    0xFF,
    0xD8,
    ...segment(0xE0, jfifPayload),
    ...segment(0xE1, exifPayload),
    ...segment(0xC0, sofPayload),
    ...segment(0xDA, sosHeader),
    ...entropy,
    0xFF,
    0xD9,
  ]);
}

Future<void> _pumpRealIo(
  WidgetTester tester, {
  int cycles = 12,
}) async {
  for (int i = 0; i < cycles; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
}

Future<void> _waitForRealAsyncCondition(
  WidgetTester tester,
  bool Function() predicate, {
  Duration timeout = const Duration(seconds: 8),
  String description = 'async condition',
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!predicate() && DateTime.now().isBefore(deadline)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 25));
  }
  await tester.pump(const Duration(milliseconds: 350));
  expect(predicate(), isTrue, reason: 'Timed out waiting for $description');
}

Future<void> _pixelTap(
  WidgetTester tester,
  Finder target, {
  Finder? scrollable,
}) async {
  if (target.evaluate().isEmpty || !tester.any(target)) {
    final scroller = scrollable ?? find.byType(Scrollable).first;
    await tester.scrollUntilVisible(target, 120, scrollable: scroller);
    await tester.pump();
  }
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.45);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 120));
  expect(target, findsOneWidget);
  final center = tester.getCenter(target);
  await tester.tapAt(center);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 150));
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  const pythonBin =
      '/Users/vedpatel/Documents/Startup/Flutter_Apps/Multiple_App/ToDo/ToDo-Backend/.venv/bin/python';
  const backendDir =
      '/Users/vedpatel/Documents/Startup/Flutter_Apps/Multiple_App/RedWhale/red_whale_backend';

  Process? uvicornProc;
  Directory? tempDocsDir;
  HttpOverrides? savedHttpOverrides;
  late int serverPort;
  late String liveBaseUrl;

  setUpAll(() async {
    savedHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = null;

    tempDocsDir = await Directory.systemTemp.createTemp('redwhale_live_e2e_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall call) async {
            if (call.method == 'getApplicationDocumentsDirectory' ||
                call.method == 'getTemporaryDirectory') {
              return tempDocsDir!.path;
            }
            return tempDocsDir!.path;
          },
        );

    final probeSocket = await ServerSocket.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    serverPort = probeSocket.port;
    await probeSocket.close();

    final serverOrigin = 'http://127.0.0.1:$serverPort';
    liveBaseUrl = '$serverOrigin/api/v1';

    uvicornProc = await Process.start(
      pythonBin,
      [
        '-m',
        'uvicorn',
        'main:app',
        '--host',
        '127.0.0.1',
        '--port',
        '$serverPort',
        '--log-level',
        'warning',
      ],
      workingDirectory: backendDir,
      environment: {
        ...Platform.environment,
        'ENVIRONMENT': 'production',
        'MONGODB_URI': '',
        'DATABASE_NAME': 'redwhale_e2e_live',
        'JWT_SECRET_KEY':
            'redwhale-v2-live-e2e-integration-secret-key-2026-secure!',
        'MEDIA_SIGNING_SECRET':
            'redwhale-v2-live-e2e-media-hmac-secret-key-2026-secure!',
        'API_PUBLIC_BASE_URL': serverOrigin,
      },
    );

    // Wait for live FastAPI Uvicorn server to accept real TCP HTTP connections
    bool ready = false;
    final deadline = DateTime.now().add(const Duration(seconds: 12));
    while (DateTime.now().isBefore(deadline)) {
      try {
        final resp = await http
            .get(Uri.parse('$serverOrigin/health'))
            .timeout(const Duration(milliseconds: 600));
        if (resp.statusCode == 200) {
          final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
          expect(decoded, equals({'status': 'ok'}));
          expect(resp.headers['x-content-type-options'], 'nosniff');
          expect(resp.headers['x-frame-options'], 'DENY');
          ready = true;
          break;
        }
      } catch (_) {}
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
    expect(
      ready,
      isTrue,
      reason: 'Live FastAPI Uvicorn server failed to boot on port $serverPort',
    );
  });

  tearDownAll(() async {
    ApiService.debugBaseUrlOverride = null;
    ConnectivityHelper.debugConnectivityOverride = null;
    uvicornProc?.kill(ProcessSignal.sigterm);
    if (uvicornProc != null) {
      await uvicornProc!.exitCode.timeout(
        const Duration(seconds: 4),
        onTimeout: () {
          uvicornProc?.kill(ProcessSignal.sigkill);
          return -1;
        },
      );
    }
    if (tempDocsDir != null && await tempDocsDir!.exists()) {
      await tempDocsDir!.delete(recursive: true);
    }
    HttpOverrides.global = savedHttpOverrides;
  });

  testWidgets(
    'FULL-STACK LIVE E2E: Guest Hold-to-Dive -> Gentle Wave -> Email Merge -> Global Wave Pulse -> History -> Offline EXIF-Stripped Photo Upload Sync -> Sanctuary -> Account Deletion Tombstone',
    (WidgetTester tester) async {
      // Restore real HTTP sockets inside testWidgets too
      HttpOverrides.global = null;
      ApiService.debugBaseUrlOverride = liveBaseUrl;
      ConnectivityHelper.debugConnectivityOverride = true;

      final semanticsHandle = tester.ensureSemantics();
      bool semanticsDisposed = false;
      void disposeSemanticsOnce() {
        if (!semanticsDisposed) {
          semanticsDisposed = true;
          semanticsHandle.dispose();
        }
      }

      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(412, 915);
      addTearDown(() {
        disposeSemanticsOnce();
        AppToast.dismiss();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      final auth = AuthProviderSignIn();
      addTearDown(auth.dispose);

      await binding.runAsync(() async {
        await auth.bootstrap();
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProviderSignIn>.value(
          value: auth,
          child: const RedWhaleApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 1400));

      // =====================================================================
      // 1. PRODUCTION LOCKDOWN VERIFICATION AGAINST LIVE FASTAPI SERVER
      // =====================================================================
      await tester.runAsync(() async {
        final serverOrigin = 'http://127.0.0.1:$serverPort';
        final docsRes = await http.get(Uri.parse('$serverOrigin/docs'));
        final openapiRes = await http.get(
          Uri.parse('$serverOrigin/openapi.json'),
        );
        final idorRes = await http.get(Uri.parse('$liveBaseUrl/task/5'));
        final spoofTzRes = await http.get(
          Uri.parse('$liveBaseUrl/task/today'),
          headers: {
            'X-Timezone-Name': 'Asia/Kolkata',
            'X-Timezone-Offset-Minutes': '-480',
          },
        );
        expect(docsRes.statusCode, 404, reason: '/docs must 404 in prod');
        expect(
          openapiRes.statusCode,
          404,
          reason: '/openapi.json must 404 in prod',
        );
        expect(
          idorRes.statusCode,
          404,
          reason: '/api/v1/task/{int} IDOR enumeration route must not exist',
        );
        expect(
          spoofTzRes.statusCode,
          400,
          reason: 'Mismatched IANA timezone vs offset header must 400',
        );
      });

      // =====================================================================
      // 2. LOGIN SCREEN -> FEATURE PREVIEW -> ZERO-FRICTION GUEST ONBOARDING
      // =====================================================================
      expect(find.byType(LoginScreen), findsOneWidget);
      await _pixelTap(tester, find.text('Hold to Dive'));
      expect(
        find.text('Try It Right Now — No Account Needed'),
        findsOneWidget,
      );
      await _pixelTap(
        tester,
        find.text('Try It Right Now — No Account Needed'),
      );
      await _waitForRealAsyncCondition(
        tester,
        () => auth.isGuest && auth.hasActiveSession,
        description: 'Guest session activation',
      );
      await tester.pump(const Duration(milliseconds: 1300));
      expect(find.byType(HomeScreen), findsOneWidget);

      // =====================================================================
      // 3. TACTILE 1.4-SECOND "HOLD TO DIVE" GESTURE -> DAILY TASK SCREEN
      // =====================================================================
      final whaleFinder = find.byType(RedWhaleVectorIllustration);
      expect(whaleFinder, findsOneWidget);
      final gesture = await tester.startGesture(tester.getCenter(whaleFinder));
      await tester.pump(); // Establish AnimationController t=0 tick
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(DailyTaskScreen), findsOneWidget);

      // =====================================================================
      // 4. 1-TAP GENTLE WAVE SWAP + REFLECTION + GUEST COMPLETION
      // =====================================================================
      await _pixelTap(
        tester,
        find.text('🌧️ Need a Gentle Wave? (1 free swap/day)'),
      );
      await tester.pump(const Duration(milliseconds: 350));
      await _pixelTap(tester, find.text('Rainy or extreme weather'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('Gentle Wave active · Tap to switch back'),
        findsOneWidget,
      );
      AppToast.dismiss();
      await tester.pump();

      const guestNote = 'Watching winter rain over warm masala chai.';
      await tester.enterText(find.byType(TextField), guestNote);
      await tester.pump();

      await _pixelTap(
        tester,
        find.text('Complete Wave & Claim +1 Fish Coin'),
      );
      await _waitForRealAsyncCondition(
        tester,
        () => auth.curTaskStatus == 'DONE' && auth.credits == 1,
        description: 'Guest quest completion',
      );
      expect(auth.streak, 1);
      expect(
        find.text('Save Your Streak & Fish Coin Forever'),
        findsOneWidget,
      );

      // =====================================================================
      // 5. GUEST -> EMAIL ACCOUNT CONVERSION (`guest_merge` OVER LIVE HTTP!)
      // =====================================================================
      await _pixelTap(tester, find.text('Save with Email'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Create Email Account'), findsOneWidget);

      final sheetFields = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      );
      expect(sheetFields, findsNWidgets(3));
      await tester.enterText(sheetFields.at(0), 'Ved Explorer');
      await tester.enterText(sheetFields.at(1), 'ved.e2e.guest@redwhale.app');
      await tester.enterText(sheetFields.at(2), 'MindfulWave2026!');
      await tester.pump();

      await _pixelTap(
        tester,
        find.text('Create Account & Sync'),
        scrollable: find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Scrollable),
            )
            .first,
      );

      await _waitForRealAsyncCondition(
        tester,
        () => auth.isAuthenticated && !auth.isGuest,
        description: 'Live FastAPI Email Registration + Guest Streak Merge',
      );
      expect(auth.authProviderKind, 'email');
      expect(auth.credits, 1);
      expect(auth.streak, 1);
      expect(auth.curTaskStatus, 'DONE');
      AppToast.dismiss();
      await tester.pump();

      // Refresh Global Wave Pulse from live FastAPI server and test Ripple + Report!
      final livePulse = await tester.runAsync(
        () => ApiService.fetchWavePulse(idToken: auth.idToken),
      );
      expect(livePulse, isNotNull);
      expect(livePulse!.completedCount, greaterThanOrEqualTo(1));
      expect(
        livePulse.reflections.any((r) => r.text == guestNote),
        isTrue,
        reason:
            'Merged Guest anonymous reflection must appear in live FastAPI Global Wave Pulse!',
      );

      // Tap Silent Ripple on the first visible reflection card in DailyTaskScreen
      final firstRippleBtn = find.textContaining('👋 Silent Ripple ·').first;
      await _pixelTap(tester, firstRippleBtn);
      await _pumpRealIo(tester);

      // =====================================================================
      // 6. POP BACK TO HOME -> SOLID DRAWER -> MY TASKS LIVE HISTORY
      // =====================================================================
      await _pixelTap(tester, find.byIcon(Icons.arrow_back_rounded));
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(
        find.textContaining('All Set Today · Next Wave in'),
        findsOneWidget,
      );

      // Open solid AppDrawer via top-left profile button
      await _pixelTap(tester, find.bySemanticsLabel(RegExp(r'^Open navigation drawer')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Ocean Home'), findsNothing);
      expect(find.text('My Tasks'), findsOneWidget);

      await _pixelTap(tester, find.text('My Tasks'));
      await _pumpRealIo(tester, cycles: 16);
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(MyTasksScreen), findsOneWidget);
      expect(find.text('Completed Today'), findsOneWidget);
      expect(find.text('“$guestNote”'), findsOneWidget);
      expect(find.textContaining('🌧️ Gentle Wave'), findsOneWidget);

      // Pop MyTasksScreen back to HomeScreen
      await _pixelTap(tester, find.byType(BackButton));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(HomeScreen), findsOneWidget);

      // Visit Ocean Sanctuary via AppDrawer and verify live FastAPI /sanctuary/unlock guard
      await _pixelTap(tester, find.bySemanticsLabel(RegExp(r'^Open navigation drawer')));
      await tester.pump(const Duration(milliseconds: 400));
      await _pixelTap(tester, find.text('Ocean Sanctuary'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(OceanSanctuaryScreen), findsOneWidget);
      expect(find.text('1 Coins'), findsOneWidget);

      await _pixelTap(
        tester,
        find.widgetWithText(
          ElevatedButton,
          'Add Streak Buoy Shield · 5 Fish Coins',
        ),
      );
      await _pumpRealIo(tester, cycles: 14);
      expect(auth.credits, 1);
      expect(auth.buoyShields, 0);
      expect(find.textContaining('Need 5 Fish Coins'), findsOneWidget);
      AppToast.dismiss();
      await tester.pump();

      await _pixelTap(tester, find.byType(BackButton));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(HomeScreen), findsOneWidget);

      // Sign out User 1 via AppDrawer
      await _pixelTap(tester, find.bySemanticsLabel(RegExp(r'^Open navigation drawer')));
      await tester.pump(const Duration(milliseconds: 400));
      await _pixelTap(tester, find.text('Log out'));
      await _waitForRealAsyncCondition(
        tester,
        () => !auth.hasActiveSession,
        description: 'User 1 sign out',
      );
      await tester.pump(const Duration(milliseconds: 1300));
      expect(find.byType(LoginScreen), findsOneWidget);

      // =====================================================================
      // 7. USER 2: LIVE REGISTER -> OFFLINE EXIF-STRIPPED PHOTO QUEUE -> SYNC
      // =====================================================================
      await _pixelTap(tester, find.text('Continue with Email'));
      await tester.pump(const Duration(milliseconds: 350));
      await _pixelTap(tester, find.text('New here? Create an Email Account'));
      await tester.pump(const Duration(milliseconds: 200));

      final user2Fields = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(user2Fields.at(0), 'Maya Ocean');
      await tester.enterText(user2Fields.at(1), 'maya.e2e.photo@redwhale.app');
      await tester.enterText(user2Fields.at(2), 'DeepOceanWave99!');
      await tester.pump();

      await _pixelTap(
        tester,
        find.text('Create Account & Sync'),
        scrollable: find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await _waitForRealAsyncCondition(
        tester,
        () => auth.isAuthenticated && auth.email == 'maya.e2e.photo@redwhale.app',
        description: 'User 2 live email registration',
      );
      AppToast.dismiss();
      await tester.pump(const Duration(milliseconds: 1300));
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(auth.curTaskStatus, 'NOT_DONE');

      // Sanitize raw camera JPEG with EXIF GPS on-device in background Isolate
      final rawCameraJpeg = _buildCameraJpegWithExifGps();
      expect(latin1.decode(rawCameraJpeg), contains('GPS:37.7749N'));
      final sanitized = await tester.runAsync(
        () => MediaCompressor.compressAndStripExifBytes(rawCameraJpeg),
      );
      expect(sanitized, isNotNull);
      expect(
        latin1.decode(sanitized!.bytes),
        isNot(contains('GPS:37.7749N')),
        reason: 'Client Isolate compressor must strip EXIF GPS before queueing!',
      );

      // Simulate User 2 completing outdoor wave while OFFLINE
      ConnectivityHelper.debugConnectivityOverride = false;
      await tester.runAsync(() async {
        await auth.recordLocalOrOfflineCompletion(
          idempotencyKey: OfflineSubmissionQueue.generateIdempotencyUuid(),
          quest: auth.todayQuest,
          reflectionNote: 'Captured coastline wave offline with zero GPS leak!',
          usedGentleSwap: false,
          sanitizedPhotoBytes: sanitized.bytes,
          photoMimeType: sanitized.mimeType,
          enqueueForServerSync: true,
        );
      });
      await tester.pump();

      expect(auth.pendingOfflineCount, 1);
      expect(find.text('☁️ Queued to sync online'), findsOneWidget);

      // Restore online connectivity -> flush offline queue over live 2-step Pre-Signed PUT!
      ConnectivityHelper.debugConnectivityOverride = true;
      await tester.runAsync(() async {
        await auth.flushOfflineQueue();
      });
      await tester.pump();

      expect(
        auth.pendingOfflineCount,
        0,
        reason: 'Offline wave + photo must flush cleanly to live FastAPI!',
      );
      expect(find.text('☁️ Queued to sync online'), findsNothing);

      // Fetch live history from FastAPI and download signed CDN media URL to verify EXIF-free bytes!
      String? signedImageUrl;
      await tester.runAsync(() async {
        final history = await ApiService.fetchTaskHistory(auth.idToken!);
        expect(history.totalCompleted, 1);
        expect(history.submissions.length, 1);
        expect(history.submissions.first.hasImage, isTrue);
        signedImageUrl = history.submissions.first.imageUrl;
        expect(signedImageUrl, isNotNull);

        final mediaGet = await http.get(Uri.parse(signedImageUrl!));
        expect(mediaGet.statusCode, 200);
        expect(
          latin1.decode(mediaGet.bodyBytes),
          isNot(contains('GPS:37.7749N')),
        );
      });

      // =====================================================================
      // 8. LIVE ACCOUNT DELETION (`DELETE /api/v1/auth/account`) + TOMBSTONE
      // =====================================================================
      final deletedUserJwt = auth.idToken!;
      await _pixelTap(tester, find.bySemanticsLabel(RegExp(r'^Open navigation drawer')));
      await tester.pump(const Duration(milliseconds: 400));
      await _pixelTap(tester, find.text('Delete account'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Delete Account?'), findsOneWidget);

      await _pixelTap(tester, find.widgetWithText(ElevatedButton, 'Delete'));
      await _waitForRealAsyncCondition(
        tester,
        () => !auth.hasActiveSession,
        description: 'Live account deletion and session wipe',
      );
      await tester.pump(const Duration(milliseconds: 1300));
      expect(find.byType(LoginScreen), findsOneWidget);

      // Verify uploaded media was purged on server (404) AND stale JWT cannot resurrect zombie account (401)!
      await tester.runAsync(() async {
        final purgedMediaRes = await http.get(Uri.parse(signedImageUrl!));
        expect(
          purgedMediaRes.statusCode,
          404,
          reason: 'DELETE /auth/account must purge uploaded media binary!',
        );

        final zombieLoginRes = await http.post(
          Uri.parse('$liveBaseUrl/auth/login'),
          headers: {'Authorization': 'Bearer $deletedUserJwt'},
        );
        expect(
          zombieLoginRes.statusCode,
          401,
          reason:
              'Deleted account tombstone must block stale JWT zombie resurrection with 401!',
        );
      });

      disposeSemanticsOnce();
      expect(tester.takeException(), isNull);
    },
  );
}

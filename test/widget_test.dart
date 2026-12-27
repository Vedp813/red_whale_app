import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:red_whale/main.dart';
import 'package:red_whale/models/task_model.dart';
import 'package:red_whale/models/user_model.dart';
import 'package:red_whale/provider/auth_provider_signin.dart';
import 'package:red_whale/screens/task_screen.dart';
import 'package:red_whale/services/api_service.dart';

void main() {
  group('Models & Local-Time Headers', () {
    test('UserModel parses daily local date, streak, and coins', () {
      final user = UserModel.fromJson({
        'uid': 'u_123',
        'email': 'friend@redwhale.app',
        'fish_coins': 7,
        'cur_streak': 4,
        'max_streak': 9,
        'cur_task_id': 2,
        'cur_task_status': 'NOT_DONE',
        'cur_task_local_date': '2026-12-25',
        'task_unlock_date': '2026-12-25T00:00:00Z',
      });

      expect(user.uid, 'u_123');
      expect(user.fishCoins, 7);
      expect(user.streak, 4);
      expect(user.maxStreak, 9);
      expect(user.curTaskId, 2);
      expect(user.curTaskStatus, 'NOT_DONE');
      expect(user.curTaskLocalDate, '2026-12-25');
      expect(user.lastUnlockDate, isNotNull);
    });

    test('ApiService.buildHeaders attaches X-Timezone-Offset-Minutes and Bearer token', () {
      final headers = ApiService.buildHeaders(idToken: 'jwt_abc');
      expect(headers['Authorization'], 'Bearer jwt_abc');
      expect(headers['X-Timezone-Offset-Minutes'], isNotNull);
      expect(int.tryParse(headers['X-Timezone-Offset-Minutes']!), isNotNull);
    });

    test('TaskHistoryResponse parses active task and submissions', () {
      final history = TaskHistoryResponse.fromJson({
        'cur_task_id': 1,
        'cur_task': 'Nature walk',
        'cur_task_status': 'DONE',
        'cur_task_local_date': '2026-12-25',
        'submissions': [
          {
            'task_id': 1,
            'task': 'Nature walk',
            'details': 'Saw redwoods!',
            'has_image': true,
            'local_date': '2026-12-25',
          },
        ],
      });

      expect(history.curTaskId, 1);
      expect(history.curTaskStatus, 'DONE');
      expect(history.submissions.length, 1);
      expect(history.submissions.first.details, 'Saw redwoods!');
      expect(history.submissions.first.hasImage, isTrue);
    });
  });

  group('UI Screens & Full-Page DailyTaskScreen', () {
    testWidgets('Renders LoginScreen when unauthenticated', (tester) async {
      final auth = AuthProviderSignIn();
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProviderSignIn>.value(
          value: auth,
          child: const MyApp(firebaseReady: true),
        ),
      );

      expect(find.text('Red Whale'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
    });

    testWidgets('Renders HomeScreen with interactive approaching whale stage', (tester) async {
      final auth = AuthProviderSignIn()
        ..setUser(
          idToken: 'test_token',
          email: 'ved@redwhale.app',
          displayName: 'Ved Patel',
          credits: 5,
          streak: 3,
          maxStreak: 6,
        );

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProviderSignIn>.value(
          value: auth,
          child: const MyApp(firebaseReady: true),
        ),
      );

      expect(find.text('Hi, Ved'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('Hold the whale for your daily task'), findsOneWidget);

      // Open the sidebar drawer: verify drawer items work and tapping outside closes back to Home
      final ScaffoldState scaffoldState = tester.firstState(find.byType(Scaffold));
      scaffoldState.openDrawer();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('My Tasks'), findsOneWidget);
      expect(find.text('Log out'), findsOneWidget);

      // Tap outside the drawer (on the right scrim) -> closes drawer back to Home without triggering whale
      await tester.tapAt(const Offset(780, 300));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(scaffoldState.isDrawerOpen, isFalse);
      expect(find.text('Hi, Ved'), findsOneWidget);
    });

    testWidgets('Full-page DailyTaskScreen splits headline & body and shows photo/note actions', (tester) async {
      final auth = AuthProviderSignIn()
        ..setUser(idToken: 'tok', credits: 4, streak: 2, maxStreak: 5);

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProviderSignIn>.value(
          value: auth,
          child: const MaterialApp(
            home: DailyTaskScreen(
              task: TaskModel(
                taskId: 0,
                task:
                    'Call an old friend: Spend 10 minutes catching up on the phone.',
              ),
              token: 'tok',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text("Today's Task"), findsOneWidget);
      expect(find.text('Call an old friend'), findsOneWidget);
      expect(
        find.text('Spend 10 minutes catching up on the phone.'),
        findsOneWidget,
      );
      expect(find.text('Take Photo'), findsOneWidget);
      expect(find.text('From Gallery'), findsOneWidget);
      expect(find.text('Submit Task'), findsOneWidget);
    });

    testWidgets('Full-page DailyTaskScreen renders celebration & midnight countdown when completed', (tester) async {
      final auth = AuthProviderSignIn()
        ..setUser(idToken: 'tok', credits: 8, streak: 4, maxStreak: 4);

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProviderSignIn>.value(
          value: auth,
          child: const MaterialApp(
            home: DailyTaskScreen(
              token: 'tok',
              alreadyCompletedToday: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text("You're all set today!"), findsOneWidget);
      expect(find.text('Back to Ocean'), findsOneWidget);
      expect(find.text('View My Tasks History'), findsOneWidget);
    });
  });
}

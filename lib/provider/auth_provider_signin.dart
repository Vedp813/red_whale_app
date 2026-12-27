import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/user_model.dart';
import '../services/api_service.dart';

class AuthProviderSignIn extends ChangeNotifier {
  final Duration _refreshBuffer = const Duration(minutes: 5);
  Timer? _refreshTimer;
  StreamSubscription<User?>? _authSub;

  bool _initializing = false;
  bool get isInitializing => _initializing;

  String? _idToken;
  String? get idToken => _idToken;

  String? _email;
  String? get email => _email;

  String? _displayName;
  String? get displayName => _displayName;

  String? _photoUrl;
  String? get photoUrl => _photoUrl;

  int _credits = 0;
  int get credits => _credits;

  int _streak = 0;
  int get streak => _streak;

  int _maxStreak = 0;
  int get maxStreak => _maxStreak;

  int _curTaskId = 0;
  int get curTaskId => _curTaskId;

  String _curTaskStatus = 'NOT_DONE';
  String get curTaskStatus => _curTaskStatus;

  bool get isAuthenticated => _idToken != null && _idToken!.isNotEmpty;

  String? get uid => FirebaseAuth.instance.currentUser?.uid;

  /// Binds to Firebase authStateChanges() so returning users automatically load
  /// their fresh token, daily task rollover, fish coins, and streaks on cold start.
  void bindFirebaseAuth() {
    if (_authSub != null) return;
    _initializing = true;

    _authSub = FirebaseAuth.instance.authStateChanges().listen(
      (User? user) async {
        if (user == null) {
          _initializing = false;
          clear();
          return;
        }

        try {
          final token = await user.getIdToken();
          if (token != null && token.isNotEmpty) {
            _idToken = token;
            _email ??= user.email;
            _displayName ??= user.displayName;
            _photoUrl ??= user.photoURL;
            _initializing = false;
            notifyListeners();
            _scheduleTokenRefresh();
            await refreshProfile();
          } else {
            _initializing = false;
            notifyListeners();
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('Auth bootstrap error: $e');
          }
          _initializing = false;
          notifyListeners();
        }
      },
      onError: (_) {
        _initializing = false;
        notifyListeners();
      },
    );
  }

  /// Syncs coins, streaks, and local-time daily task status from the backend.
  Future<UserModel?> refreshProfile() async {
    final token = await getFreshIdToken(forceRefresh: false) ?? _idToken;
    if (token == null || token.isEmpty) return null;
    try {
      final userInfo = await ApiService.fetchLoginInfo(token);
      _credits = userInfo.fishCoins;
      _streak = userInfo.streak;
      _maxStreak = userInfo.maxStreak;
      _curTaskId = userInfo.curTaskId;
      _curTaskStatus = userInfo.curTaskStatus;
      if (userInfo.email != null && userInfo.email!.isNotEmpty) {
        _email = userInfo.email;
      }
      notifyListeners();
      return userInfo;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('refreshProfile error: $e');
      }
      return null;
    }
  }

  /// Applies updated stats returned immediately by POST /api/v1/submit/task.
  void applyTaskSubmissionResult(Map<String, dynamic> response) {
    if (response['fish_coins'] is num) {
      _credits = (response['fish_coins'] as num).toInt();
    } else {
      _credits += 1;
    }

    final rawStreak = response['cur_streak'] ?? response['streak'];
    if (rawStreak is num) {
      _streak = rawStreak.toInt();
    } else {
      _streak += 1;
    }

    if (response['max_streak'] is num) {
      _maxStreak = (response['max_streak'] as num).toInt();
    } else if (_streak > _maxStreak) {
      _maxStreak = _streak;
    }

    if (response['cur_task_status'] is String) {
      _curTaskStatus = response['cur_task_status'] as String;
    } else {
      _curTaskStatus = 'DONE';
    }
    notifyListeners();
  }

  void _scheduleTokenRefresh() {
    _refreshTimer?.cancel();
    if (_idToken == null || _idToken!.isEmpty) return;

    try {
      final parts = _idToken!.split('.');
      if (parts.length != 3) return;
      final normalized = base64.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final exp = RegExp(r'"exp":(\d+)').firstMatch(decoded)?.group(1);
      if (exp == null) return;
      final expiry =
          DateTime.fromMillisecondsSinceEpoch(int.parse(exp) * 1000);
      final refreshAt = expiry.subtract(_refreshBuffer);
      final delay = refreshAt.difference(DateTime.now());
      if (delay.isNegative) {
        unawaited(_refreshIdToken());
      } else {
        _refreshTimer = Timer(delay, () {
          unawaited(_refreshIdToken());
        });
      }
    } catch (_) {}
  }

  Future<void> _refreshIdToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final freshToken = await user.getIdToken(true);
      if (freshToken != null &&
          freshToken.isNotEmpty &&
          freshToken != _idToken) {
        _idToken = freshToken;
        notifyListeners();
      }
      _scheduleTokenRefresh();
    } catch (_) {}
  }

  Future<String?> getFreshIdToken({bool forceRefresh = false}) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return _idToken;
      final fresh = await user.getIdToken(forceRefresh);
      if (fresh != null && fresh.isNotEmpty && fresh != _idToken) {
        _idToken = fresh;
        notifyListeners();
        _scheduleTokenRefresh();
      }
      return fresh;
    } catch (_) {
      return _idToken;
    }
  }

  void setUser({
    required String idToken,
    String? email,
    String? displayName,
    String? photoUrl,
    int? credits,
    int? streak,
    int? maxStreak,
    int? curTaskId,
    String? curTaskStatus,
  }) {
    _idToken = idToken;
    _email = email;
    _displayName = displayName;
    _photoUrl = photoUrl;
    if (credits != null) _credits = credits;
    if (streak != null) _streak = streak;
    if (maxStreak != null) _maxStreak = maxStreak;
    if (curTaskId != null) _curTaskId = curTaskId;
    if (curTaskStatus != null) _curTaskStatus = curTaskStatus;
    _initializing = false;
    notifyListeners();
    _scheduleTokenRefresh();
  }

  Future<void> signOut() async {
    _refreshTimer?.cancel();
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    clear();
  }

  Future<void> deleteAccount() async {
    final token = await getFreshIdToken(forceRefresh: false) ?? _idToken;
    if (token != null && token.isNotEmpty) {
      await ApiService.deleteAccount(token);
    }
    try {
      await FirebaseAuth.instance.currentUser?.delete();
    } catch (_) {}
    await signOut();
  }

  void clear() {
    _refreshTimer?.cancel();
    _idToken = null;
    _email = null;
    _displayName = null;
    _photoUrl = null;
    _credits = 0;
    _streak = 0;
    _maxStreak = 0;
    _curTaskId = 0;
    _curTaskStatus = 'NOT_DONE';
    notifyListeners();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _authSub?.cancel();
    super.dispose();
  }
}

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;


class AuthProviderSignIn extends ChangeNotifier {
  final Duration _refreshBuffer = const Duration(minutes: 5);
  bool _autoRefreshStarted = false;

  void startAutoRefresh() {
    if (_autoRefreshStarted) return;
    _autoRefreshStarted = true;
    _scheduleTokenRefresh();
  }

  void _scheduleTokenRefresh() async {
    if (_idToken == null) return;
    try {
      final parts = _idToken!.split('.');
      if (parts.length != 3) return;
      final payload = parts[1];
      final normalized = base64.normalize(payload);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final exp = RegExp(r'"exp":(\d+)').firstMatch(decoded)?.group(1);
      if (exp == null) return;
      final expiry = DateTime.fromMillisecondsSinceEpoch(int.parse(exp) * 1000);
      final now = DateTime.now();
      final refreshAt = expiry.subtract(_refreshBuffer);
      final delay = refreshAt.difference(now);
      if (delay.isNegative) {
        await _refreshIdToken();
      } else {
        Future.delayed(delay, () async {
          await _refreshIdToken();
        });
      }
    } catch (_) {}
  }

  Future<void> _refreshIdToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final freshToken = await user.getIdToken(true);
    if (freshToken != null && freshToken != _idToken) {
      _idToken = freshToken;
      notifyListeners();
    }
    _scheduleTokenRefresh();
  }

  DateTime? _premiumExpiryDate;
  DateTime? get premiumExpiryDate => _premiumExpiryDate;

  Future<void> fetchUserInfoAndPreferredColumns({required String baseUrl}) async {
    if (idToken == null) return;
    try {
      final response = await http.post(
        Uri.parse("$baseUrl/api/v1/auth/login?t=${DateTime.now().millisecondsSinceEpoch}"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $idToken",
        },
      );
      if (response.statusCode == 200) {
        final Map<String, dynamic> userInfo = response.body.isNotEmpty ? Map<String, dynamic>.from(jsonDecode(response.body)) : {};
        if (userInfo['preferred_columns'] != null) {
          setPreferredColumns(List<String>.from(userInfo['preferred_columns']));
        }
        if (userInfo['credits'] != null) {
          _credits = userInfo['credits'];
        }
        if (userInfo['streak'] != null) {
          final val = userInfo['streak'];
          _streak = (val is int) ? val : int.tryParse(val.toString()) ?? _streak;
        }
        if (userInfo['max_streak'] != null) {
          final ms = userInfo['max_streak'];
          _maxStreak = (ms is int) ? ms : int.tryParse(ms.toString()) ?? _maxStreak;
        }
        if (userInfo['premium_expiry_date'] != null) {
          _premiumExpiryDate = DateTime.tryParse(userInfo['premium_expiry_date']);
        }
        notifyListeners();
      }
    } catch (e) {
      // ignore
    }
  }

  int _credits = 0;
  int get credits => _credits;
  int _streak = 0;
  int? get streak => _streak;
  int _maxStreak = 0;
  int? get maxStreak => _maxStreak;

  List<String>? _preferredColumns;
  List<String>? get preferredColumns => _preferredColumns;

  void setPreferredColumns(List<String> columns) {
    _preferredColumns = columns;
    notifyListeners();
  }

  bool get isTokenExpired {
    if (_idToken == null || _idToken!.isEmpty) return true;
    try {
      final parts = _idToken!.split('.');
      if (parts.length != 3) return true;
      final payload = parts[1];
      final normalized = base64.normalize(payload);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final exp = RegExp(r'"exp":(\d+)').firstMatch(decoded)?.group(1);
      if (exp == null) return true;
      final expiry = DateTime.fromMillisecondsSinceEpoch(int.parse(exp) * 1000);
      return DateTime.now().isAfter(expiry);
    } catch (_) {
      return true;
    }
  }

  String? get uid => FirebaseAuth.instance.currentUser?.uid;
  String? _idToken;
  String? get idToken => _idToken;

  Future<String?> getFreshIdToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final fresh = await user.getIdToken(true);
    if (fresh != null && fresh.isNotEmpty && fresh != _idToken) {
      _idToken = fresh;
      notifyListeners();
      startAutoRefresh();
    }
    return fresh;
  }

  void checkAndClearIfExpired() {
    if (isTokenExpired) {
      clear();
    }
  }

  String? _email;
  String? get email => _email;

  String? _displayName;
  String? get displayName => _displayName;

  String? _photoUrl;
  String? get photoUrl => _photoUrl;

  void setUser({required String idToken, String? email, String? displayName, String? photoUrl, int? credits, int? streak, int? maxStreak}) {
    _idToken = idToken;
    _email = email;
    _displayName = displayName;
    _photoUrl = photoUrl;
    if (credits != null) _credits = credits;
    if (streak != null) _streak = streak;
    if (maxStreak != null) _maxStreak = maxStreak;
    notifyListeners();
    startAutoRefresh();
  }

  Future<void> signOut() async {
    try {
      // Sign out Google and Firebase. `setPersistence` is a web-only API
      // and isn't available on native platforms, so we avoid calling it here.
      await GoogleSignIn.instance.signOut();
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    clear();
  }

  void clear() {
    _idToken = null;
    _email = null;
    _displayName = null;
    _photoUrl = null;
    _credits = 0;
    _streak = 0;
    _maxStreak = 0;
    _preferredColumns = null;
    _premiumExpiryDate = null;
    notifyListeners();
  }

}

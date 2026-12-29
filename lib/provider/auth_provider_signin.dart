import 'dart:async';
import 'dart:convert';
import 'dart:io' show File, Platform;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/local_quest_catalog.dart';
import '../models/task_model.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/connectivity_helper.dart';
import '../services/notification_service.dart';
import '../services/offline_submission_queue.dart';
import '../services/timezone_helper.dart';

class AuthProviderSignIn extends ChangeNotifier {
  static const String _kEmailTokenKey = 'redwhale_email_jwt_v2';
  static const String _kEmailAddrKey = 'redwhale_email_addr_v2';
  static const String _kDisplayNameKey = 'redwhale_display_name_v2';
  static const String _kIsGuestKey = 'redwhale_is_guest_v2';
  static const String _kGuestStateKey = 'redwhale_guest_state_v2';
  static const String _kCachedQuestKey = 'redwhale_cached_today_quest_v2';

  final Duration _refreshBuffer = const Duration(minutes: 5);
  Timer? _refreshTimer;
  StreamSubscription<User?>? _authSub;

  bool _initializing = false;
  bool get isInitializing => _initializing;

  bool _firebaseReady = false;
  bool get isFirebaseReady => _firebaseReady;

  bool _isGuest = false;
  bool get isGuest => _isGuest;

  String _authProviderKind = 'none'; // 'google' | 'email' | 'guest' | 'none'
  String get authProviderKind => _authProviderKind;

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

  int _buoyShields = 0;
  int get buoyShields => _buoyShields;

  List<String> _unlockedThemes = ['classic_deep'];
  List<String> get unlockedThemes => List.unmodifiable(_unlockedThemes);

  String _activeTheme = 'classic_deep';
  String get activeTheme => _activeTheme;

  List<String> _unlockedCompanions = [];
  List<String> get unlockedCompanions => List.unmodifiable(_unlockedCompanions);

  String? _activeCompanion;
  String? get activeCompanion => _activeCompanion;

  int _curTaskId = 0;
  int get curTaskId => _curTaskId;

  String _curTaskStatus = 'NOT_DONE';
  String get curTaskStatus => _curTaskStatus;

  String? _lastCompletedLocalDate;
  String? _guestLastNote;
  bool _guestLastGentleSwap = false;
  String? _guestLastGentleReason;
  List<TaskSubmissionItem> _guestHistory = [];
  List<TaskSubmissionItem> get guestHistory => List.unmodifiable(_guestHistory);

  int _pendingOfflineCount = 0;
  int get pendingOfflineCount => _pendingOfflineCount;

  TaskModel _todayQuest = LocalQuestCatalog.questForLocalDate();
  TaskModel get todayQuest => _todayQuest;

  GlobalWavePulseModel _lastWavePulse = LocalQuestCatalog.fallbackWavePulse();
  GlobalWavePulseModel get lastWavePulse => _lastWavePulse;

  bool get isAuthenticated => _idToken != null && _idToken!.isNotEmpty;
  bool get hasActiveSession => isAuthenticated || _isGuest;

  /// Non-blocking post-frame bootstrap: eliminates the 37-frame cold-start main-thread stall!
  Future<void> bootstrap() async {
    _todayQuest = LocalQuestCatalog.questForLocalDate();
    _curTaskId = _todayQuest.taskId;

    try {
      final prefs = await SharedPreferences.getInstance();
      _restoreCachedQuest(prefs);
      await _refreshPendingQueueCount();

      final savedEmailJwt = prefs.getString(_kEmailTokenKey);
      final savedGuest = prefs.getBool(_kIsGuestKey) ?? false;

      if (savedEmailJwt != null && savedEmailJwt.isNotEmpty) {
        _idToken = savedEmailJwt;
        _email = prefs.getString(_kEmailAddrKey);
        _displayName = prefs.getString(_kDisplayNameKey) ?? 'Explorer';
        _authProviderKind = 'email';
        _restoreLocalProfileSnapshot(prefs);
        notifyListeners();
        unawaited(_backgroundWarmupAndSync(bindFirebase: false));
        return;
      }

      if (savedGuest) {
        _isGuest = true;
        _authProviderKind = 'guest';
        _displayName = 'Mindful Explorer';
        _restoreLocalProfileSnapshot(prefs);
        _rolloverGuestDailyState();
        notifyListeners();
        unawaited(_backgroundWarmupAndSync(bindFirebase: false));
        return;
      }

      // Check Firebase session asynchronously off the critical first frame
      unawaited(_backgroundWarmupAndSync(bindFirebase: true));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Bootstrap warning: $e');
      }
    }
  }

  Future<void> _backgroundWarmupAndSync({required bool bindFirebase}) async {
    unawaited(NotificationService.init());
    unawaited(prefetchTodayQuest());

    final fbOk = await ensureFirebaseReady();
    if (bindFirebase && fbOk) {
      bindFirebaseAuth();
    }
    if (isAuthenticated) {
      await flushOfflineQueue();
      await refreshProfile();
    }
  }

  Future<bool> ensureFirebaseReady() async {
    if (_firebaseReady) return true;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _firebaseReady = true;
      return true;
    } catch (_) {
      try {
        if (!kIsWeb && (Platform.isIOS || Platform.isMacOS)) {
          await Firebase.initializeApp(
            options: const FirebaseOptions(
              apiKey: 'AIzaSyCcRSR22yeR2SmIjD4_Tym0HwPZEQglRF4',
              appId: '1:595215367350:ios:db0ec32ab63ed2badcfa17',
              messagingSenderId: '595215367350',
              projectId: 'redwhale-backend',
              storageBucket: 'redwhale-backend.firebasestorage.app',
              iosClientId:
                  '595215367350-sao895m18ugt8baug0860kibf0fv2f61.apps.googleusercontent.com',
              iosBundleId: 'com.redwhale.app',
            ),
          );
          _firebaseReady = true;
          return true;
        }
      } catch (_) {}
      return false;
    }
  }

  void bindFirebaseAuth() {
    if (_authSub != null || !_firebaseReady) return;

    _authSub = FirebaseAuth.instance.authStateChanges().listen((
      User? user,
    ) async {
      if (user == null) {
        if (_authProviderKind == 'google') {
          clear();
        }
        return;
      }

      try {
        final token = await user.getIdToken();
        if (token != null && token.isNotEmpty) {
          _isGuest = false;
          _authProviderKind = 'google';
          _idToken = token;
          _email ??= user.email;
          _displayName ??= user.displayName ?? 'Explorer';
          _photoUrl ??= user.photoURL;
          _initializing = false;
          notifyListeners();
          _scheduleTokenRefresh();
          await flushOfflineQueue();
          await refreshProfile();
        }
      } catch (_) {
        _initializing = false;
        notifyListeners();
      }
    }, onError: (_) {});
  }

  /// Instant Guest-First Onboarding ("Dive In Now — No Account Needed").
  Future<void> enterGuestMode() async {
    _isGuest = true;
    _authProviderKind = 'guest';
    _idToken = null;
    _displayName = 'Mindful Explorer';
    _todayQuest = LocalQuestCatalog.questForLocalDate();
    _curTaskId = _todayQuest.taskId;
    _rolloverGuestDailyState();
    notifyListeners();
    await _persistLocalProfileSnapshot();
    unawaited(prefetchTodayQuest());
  }

  void _rolloverGuestDailyState() {
    final todayIso = LocalQuestCatalog.formatIsoLocalDate(DateTime.now());
    _todayQuest = LocalQuestCatalog.questForLocalDate();
    _curTaskId = _todayQuest.taskId;

    if (_lastCompletedLocalDate == todayIso) {
      _curTaskStatus = 'DONE';
      return;
    }

    _curTaskStatus = 'NOT_DONE';
    if (_lastCompletedLocalDate != null &&
        _lastCompletedLocalDate!.isNotEmpty) {
      final prev = DateTime.tryParse(_lastCompletedLocalDate!);
      if (prev != null) {
        final now = DateTime.now();
        final todayOnly = DateTime(now.year, now.month, now.day);
        final prevOnly = DateTime(prev.year, prev.month, prev.day);
        final diff = todayOnly.difference(prevOnly).inDays;
        if (diff > 2 || (diff == 2 && _buoyShields <= 0)) {
          _streak = 0;
        }
      }
    }
  }

  /// Builds the optional `guest_merge` payload when a Guest converts to Google or Email Auth!
  Map<String, dynamic>? buildPendingGuestMergePayload() {
    final todayIso = LocalQuestCatalog.formatIsoLocalDate(DateTime.now());
    if (!_isGuest || _lastCompletedLocalDate != todayIso) return null;
    return {
      'quest_date': todayIso,
      'reflection_note': _guestLastNote ?? '',
      'used_gentle_swap': _guestLastGentleSwap,
      'gentle_reason': _guestLastGentleReason,
      'idempotency_key': 'guest-merge-$todayIso',
    };
  }

  Future<void> applyAuthenticatedUser({
    required String idToken,
    required String providerKind,
    required UserModel userInfo,
    String? fallbackDisplayName,
    String? photoUrl,
  }) async {
    _isGuest = false;
    _authProviderKind = providerKind;
    _idToken = idToken;
    _email = userInfo.email ?? _email;
    _displayName = (userInfo.displayName?.trim().isNotEmpty == true)
        ? userInfo.displayName
        : (fallbackDisplayName ?? _displayName ?? 'Explorer');
    if (photoUrl != null) _photoUrl = photoUrl;
    _applyUserModelFields(userInfo);
    _initializing = false;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kIsGuestKey, false);
    if (providerKind == 'email') {
      await prefs.setString(_kEmailTokenKey, idToken);
      if (_email != null) await prefs.setString(_kEmailAddrKey, _email!);
      if (_displayName != null) {
        await prefs.setString(_kDisplayNameKey, _displayName!);
      }
    }
    await _persistLocalProfileSnapshot();
    if (providerKind == 'google') {
      _scheduleTokenRefresh();
    }
    unawaited(flushOfflineQueue());
  }

  void _applyUserModelFields(UserModel u) {
    _credits = u.fishCoins;
    _streak = u.streak;
    _maxStreak = u.maxStreak;
    _buoyShields = u.buoyShields;
    _unlockedThemes = List<String>.from(u.unlockedThemes);
    _activeTheme = u.activeTheme;
    _unlockedCompanions = List<String>.from(u.unlockedCompanions);
    _activeCompanion = u.activeCompanion;
    _curTaskId = u.curTaskId;
    _curTaskStatus = u.curTaskStatus;
    if (u.curTaskStatus.toUpperCase() == 'DONE') {
      _lastCompletedLocalDate =
          u.curTaskLocalDate ??
          LocalQuestCatalog.formatIsoLocalDate(DateTime.now());
    }
  }

  /// Pre-caches today's quest (`primary` + `gentle_task`) locally so "Hold to Dive" opens in 0ms!
  Future<TaskModel> prefetchTodayQuest() async {
    final todayIso = LocalQuestCatalog.formatIsoLocalDate(DateTime.now());
    if (_todayQuest.questDate != todayIso) {
      _todayQuest = LocalQuestCatalog.questForLocalDate();
    }

    try {
      final token = isAuthenticated
          ? (await getFreshIdToken() ?? _idToken)
          : null;
      final remote = await ApiService.fetchTodayQuest(idToken: token);
      if (remote.task.isNotEmpty) {
        _todayQuest = remote;
        _curTaskId = remote.taskId;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kCachedQuestKey, jsonEncode(remote.toJson()));
        notifyListeners();
      }
    } catch (_) {
      // Offline or cold backend: instant local catalog fallback keeps Dive 0ms!
    }
    return _todayQuest;
  }

  void _restoreCachedQuest(SharedPreferences prefs) {
    final raw = prefs.getString(_kCachedQuestKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = TaskModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      final todayIso = LocalQuestCatalog.formatIsoLocalDate(DateTime.now());
      if (decoded.questDate == todayIso && decoded.task.isNotEmpty) {
        _todayQuest = decoded;
        _curTaskId = decoded.taskId;
      }
    } catch (_) {}
  }

  Future<UserModel?> refreshProfile() async {
    if (_isGuest) {
      _rolloverGuestDailyState();
      notifyListeners();
      return null;
    }
    final token = await getFreshIdToken(forceRefresh: false) ?? _idToken;
    if (token == null || token.isEmpty) return null;
    try {
      await flushOfflineQueue();
      final userInfo = await ApiService.fetchLoginInfo(token);
      _applyUserModelFields(userInfo);
      if (userInfo.email != null && userInfo.email!.isNotEmpty) {
        _email = userInfo.email;
      }
      if (userInfo.displayName != null && userInfo.displayName!.isNotEmpty) {
        _displayName = userInfo.displayName;
      }
      await _persistLocalProfileSnapshot();
      notifyListeners();
      return userInfo;
    } catch (_) {
      return null;
    }
  }

  /// Completes today's quest in Guest mode OR queues it safely offline when outdoors without signal!
  Future<Map<String, dynamic>> recordLocalOrOfflineCompletion({
    required String idempotencyKey,
    required TaskModel quest,
    required String reflectionNote,
    required bool usedGentleSwap,
    String? gentleReason,
    bool shareAnonymously = true,
    Uint8List? sanitizedPhotoBytes,
    String? photoMimeType,
    required bool enqueueForServerSync,
  }) async {
    final now = DateTime.now();
    final todayIso = quest.questDate.isNotEmpty
        ? quest.questDate
        : LocalQuestCatalog.formatIsoLocalDate(now);
    final chosenText =
        usedGentleSwap && quest.gentleTask.isNotEmpty
            ? quest.gentleTask
            : quest.task;

    if (enqueueForServerSync) {
      String? savedPath;
      if (sanitizedPhotoBytes != null &&
          sanitizedPhotoBytes.isNotEmpty &&
          photoMimeType != null) {
        savedPath = await OfflineSubmissionQueue.persistSanitizedPhotoForQueue(
          sanitizedPhotoBytes,
          idempotencyKey,
          photoMimeType,
        );
      }
      await OfflineSubmissionQueue.enqueue(
        PendingWaveSubmission(
          idempotencyKey: idempotencyKey,
          questDate: todayIso,
          taskId: quest.taskId,
          taskText: chosenText,
          completedAtUtc: now.toUtc().toIso8601String(),
          ianaTimezone: TimezoneHelper.resolveCanonicalIanaTimezone(now),
          tzOffsetMinutes: now.timeZoneOffset.inMinutes,
          reflectionNote: reflectionNote,
          usedGentleSwap: usedGentleSwap,
          gentleReason: gentleReason,
          shareAnonymously: shareAnonymously,
          localMediaPath: savedPath,
          mimeType: photoMimeType,
        ),
      );
      await _refreshPendingQueueCount();
    }

    if (_lastCompletedLocalDate != todayIso) {
      // Check Buoy Shield rescue if 1 day was missed in Guest mode
      if (_lastCompletedLocalDate != null) {
        final prev = DateTime.tryParse(_lastCompletedLocalDate!);
        if (prev != null) {
          final diff = DateTime(
            now.year,
            now.month,
            now.day,
          ).difference(DateTime(prev.year, prev.month, prev.day)).inDays;
          if (diff == 2 && _buoyShields > 0) {
            _buoyShields -= 1;
            _streak += 1;
          } else if (diff <= 1) {
            _streak += 1;
          } else {
            _streak = 1;
          }
        } else {
          _streak += 1;
        }
      } else {
        _streak = 1;
      }
      if (_streak > _maxStreak) _maxStreak = _streak;
      _credits += 1;
    }

    _curTaskStatus = 'DONE';
    _lastCompletedLocalDate = todayIso;
    _guestLastNote = reflectionNote;
    _guestLastGentleSwap = usedGentleSwap;
    _guestLastGentleReason = gentleReason;

    _guestHistory.removeWhere((e) => e.localDate == todayIso);
    _guestHistory.insert(
      0,
      TaskSubmissionItem(
        taskId: quest.taskId,
        task: chosenText,
        details: reflectionNote,
        usedGentleSwap: usedGentleSwap,
        hasImage:
            sanitizedPhotoBytes != null && sanitizedPhotoBytes.isNotEmpty,
        localDate: todayIso,
        pendingOfflineSync: enqueueForServerSync,
      ),
    );

    _lastWavePulse = LocalQuestCatalog.fallbackWavePulse(now);
    await _persistLocalProfileSnapshot();
    unawaited(NotificationService.onDailyQuestCompletedToday());
    notifyListeners();

    return {
      'status': 'queued_offline',
      'fish_coins': _credits,
      'cur_streak': _streak,
      'max_streak': _maxStreak,
      'cur_task_status': 'DONE',
      'queued_offline': enqueueForServerSync,
    };
  }

  /// Flushes any outdoor offline quest completions idempotently once online!
  Future<void> flushOfflineQueue() async {
    if (!isAuthenticated) return;
    final pending = await OfflineSubmissionQueue.loadAll();
    _pendingOfflineCount = pending.length;
    if (pending.isEmpty) return;

    final online = await ConnectivityHelper.hasInternetConnection();
    if (!online) return;

    final token = await getFreshIdToken() ?? _idToken;
    if (token == null || token.isEmpty) return;

    for (final item in pending) {
      try {
        String? uploadedMediaKey;
        if (!kIsWeb &&
            item.localMediaPath != null &&
            item.mimeType != null &&
            await File(item.localMediaPath!).exists()) {
          final bytes = await File(item.localMediaPath!).readAsBytes();
          uploadedMediaKey = await ApiService.uploadSanitizedMedia(
            idToken: token,
            sanitizedBytes: bytes,
            mimeType: item.mimeType!,
          );
        }

        final resp = await ApiService.submitTaskV2(
          idToken: token,
          idempotencyKey: item.idempotencyKey,
          questDate: item.questDate,
          reflectionNote: item.reflectionNote,
          usedGentleSwap: item.usedGentleSwap,
          gentleReason: item.gentleReason,
          mediaKey: uploadedMediaKey,
          shareAnonymously: item.shareAnonymously,
          overrideIanaTz: item.ianaTimezone,
          overrideOffsetMinutes: item.tzOffsetMinutes,
        );

        applyTaskSubmissionResult(resp);
        await OfflineSubmissionQueue.removeByIdempotencyKey(
          item.idempotencyKey,
        );
      } on ApiException catch (e) {
        // 400 already completed today -> safe to dequeue
        if (e.statusCode == 400 || e.statusCode == 409) {
          await OfflineSubmissionQueue.removeByIdempotencyKey(
            item.idempotencyKey,
          );
        }
      } catch (_) {
        break;
      }
    }
    await _refreshPendingQueueCount();
    notifyListeners();
  }

  Future<void> _refreshPendingQueueCount() async {
    final items = await OfflineSubmissionQueue.loadAll();
    _pendingOfflineCount = items.length;
  }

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

    if (response['buoy_shields'] is num) {
      _buoyShields = (response['buoy_shields'] as num).toInt();
    }

    if (response['cur_task_status'] is String) {
      _curTaskStatus = response['cur_task_status'] as String;
    } else {
      _curTaskStatus = 'DONE';
    }

    if (response['global_wave_pulse'] is Map) {
      _lastWavePulse = GlobalWavePulseModel.fromJson(
        Map<String, dynamic>.from(response['global_wave_pulse'] as Map),
      );
    }

    _lastCompletedLocalDate = LocalQuestCatalog.formatIsoLocalDate(
      DateTime.now(),
    );
    unawaited(_persistLocalProfileSnapshot());
    unawaited(NotificationService.onDailyQuestCompletedToday());
    notifyListeners();
  }

  /// Unlocks a Streak Buoy Shield (`5`), Ocean Depth Theme (`10–25`), or Reef Companion (`15`).
  Future<void> unlockSanctuaryItem({
    required String itemType,
    required String itemId,
    required int cost,
  }) async {
    if (isAuthenticated) {
      final token = await getFreshIdToken() ?? _idToken!;
      final updated = await ApiService.unlockSanctuaryItem(
        idToken: token,
        itemType: itemType,
        itemId: itemId,
      );
      _applyUserModelFields(updated);
      await _persistLocalProfileSnapshot();
      notifyListeners();
      return;
    }

    // Local Guest Sanctuary support
    if (_credits < cost) {
      throw ApiException(400, '{"detail":"Need $cost Fish Coins to unlock."}');
    }
    if (itemType == 'buoy_shield') {
      if (_buoyShields >= 2) {
        throw const ApiException(
          400,
          '{"detail":"Maximum of 2 Streak Buoy Shields active."}',
        );
      }
      _credits -= cost;
      _buoyShields += 1;
    } else if (itemType == 'theme') {
      if (!_unlockedThemes.contains(itemId)) {
        _credits -= cost;
        _unlockedThemes = [..._unlockedThemes, itemId];
      }
      _activeTheme = itemId;
    } else if (itemType == 'companion') {
      if (!_unlockedCompanions.contains(itemId)) {
        _credits -= cost;
        _unlockedCompanions = [..._unlockedCompanions, itemId];
      }
      _activeCompanion = itemId;
    }
    await _persistLocalProfileSnapshot();
    notifyListeners();
  }

  Future<void> equipSanctuaryItem({
    required String itemType,
    String? itemId,
  }) async {
    if (isAuthenticated) {
      final token = await getFreshIdToken() ?? _idToken!;
      final updated = await ApiService.equipSanctuaryItem(
        idToken: token,
        itemType: itemType,
        itemId: itemId,
      );
      _applyUserModelFields(updated);
      await _persistLocalProfileSnapshot();
      notifyListeners();
      return;
    }

    if (itemType == 'theme' && itemId != null && _unlockedThemes.contains(itemId)) {
      _activeTheme = itemId;
    } else if (itemType == 'companion') {
      _activeCompanion = (itemId == null || itemId == 'none') ? null : itemId;
    }
    await _persistLocalProfileSnapshot();
    notifyListeners();
  }

  Future<void> _persistLocalProfileSnapshot() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kIsGuestKey, _isGuest);
      await prefs.setString(
        _kGuestStateKey,
        jsonEncode({
          'credits': _credits,
          'streak': _streak,
          'max_streak': _maxStreak,
          'buoy_shields': _buoyShields,
          'unlocked_themes': _unlockedThemes,
          'active_theme': _activeTheme,
          'unlocked_companions': _unlockedCompanions,
          'active_companion': _activeCompanion,
          'last_completed_local_date': _lastCompletedLocalDate,
          'guest_last_note': _guestLastNote,
          'guest_last_gentle_swap': _guestLastGentleSwap,
          'guest_last_gentle_reason': _guestLastGentleReason,
          'guest_history': _guestHistory.map((e) => e.toJson()).toList(),
        }),
      );
    } catch (_) {}
  }

  void _restoreLocalProfileSnapshot(SharedPreferences prefs) {
    final raw = prefs.getString(_kGuestStateKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      _credits = (map['credits'] as num?)?.toInt() ?? 0;
      _streak = (map['streak'] as num?)?.toInt() ?? 0;
      _maxStreak = (map['max_streak'] as num?)?.toInt() ?? 0;
      _buoyShields = (map['buoy_shields'] as num?)?.toInt() ?? 0;
      if (map['unlocked_themes'] is List) {
        _unlockedThemes = (map['unlocked_themes'] as List)
            .map((e) => e.toString())
            .toList();
      }
      _activeTheme = (map['active_theme'] ?? 'classic_deep').toString();
      if (map['unlocked_companions'] is List) {
        _unlockedCompanions = (map['unlocked_companions'] as List)
            .map((e) => e.toString())
            .toList();
      }
      _activeCompanion = map['active_companion']?.toString();
      _lastCompletedLocalDate = map['last_completed_local_date']?.toString();
      _guestLastNote = map['guest_last_note']?.toString();
      _guestLastGentleSwap = map['guest_last_gentle_swap'] == true;
      _guestLastGentleReason = map['guest_last_gentle_reason']?.toString();
      if (map['guest_history'] is List) {
        _guestHistory = (map['guest_history'] as List)
            .whereType<Map>()
            .map(
              (e) => TaskSubmissionItem.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
      }
      final todayIso = LocalQuestCatalog.formatIsoLocalDate(DateTime.now());
      _curTaskStatus = (_lastCompletedLocalDate == todayIso)
          ? 'DONE'
          : 'NOT_DONE';
    } catch (_) {}
  }

  void _scheduleTokenRefresh() {
    _refreshTimer?.cancel();
    if (_idToken == null || _idToken!.isEmpty || _authProviderKind != 'google') {
      return;
    }

    try {
      final parts = _idToken!.split('.');
      if (parts.length != 3) return;
      final normalized = base64.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final exp = RegExp(r'"exp":(\d+)').firstMatch(decoded)?.group(1);
      if (exp == null) return;
      final expiry = DateTime.fromMillisecondsSinceEpoch(int.parse(exp) * 1000);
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
    if (!_firebaseReady || _authProviderKind != 'google') return;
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
    if (_authProviderKind == 'email') return _idToken;
    if (!_firebaseReady) return _idToken;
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

  Future<void> signOut() async {
    _refreshTimer?.cancel();
    if (_authProviderKind == 'google') {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
      if (_firebaseReady) {
        try {
          await FirebaseAuth.instance.signOut();
        } catch (_) {}
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kEmailTokenKey);
    await prefs.remove(_kEmailAddrKey);
    await prefs.remove(_kDisplayNameKey);
    await prefs.setBool(_kIsGuestKey, false);
    clear();
  }

  Future<void> deleteAccount() async {
    final token = await getFreshIdToken(forceRefresh: false) ?? _idToken;
    if (token != null && token.isNotEmpty) {
      await ApiService.deleteAccount(token);
    }
    if (_authProviderKind == 'google' && _firebaseReady) {
      try {
        await FirebaseAuth.instance.currentUser?.delete();
      } catch (_) {}
    }
    await OfflineSubmissionQueue.clearAll();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kGuestStateKey);
    await signOut();
  }

  void clear() {
    _refreshTimer?.cancel();
    _isGuest = false;
    _authProviderKind = 'none';
    _idToken = null;
    _email = null;
    _displayName = null;
    _photoUrl = null;
    _credits = 0;
    _streak = 0;
    _maxStreak = 0;
    _buoyShields = 0;
    _unlockedThemes = ['classic_deep'];
    _activeTheme = 'classic_deep';
    _unlockedCompanions = [];
    _activeCompanion = null;
    _curTaskStatus = 'NOT_DONE';
    _lastCompletedLocalDate = null;
    _guestHistory = [];
    notifyListeners();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _authSub?.cancel();
    super.dispose();
  }
}

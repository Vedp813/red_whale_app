import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/task_model.dart';
import '../models/user_model.dart';
import 'timezone_helper.dart';

class ApiException implements Exception {
  final int statusCode;
  final String body;

  const ApiException(this.statusCode, this.body);

  String get userMessage {
    if (body.isNotEmpty) {
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map && decoded['detail'] != null) {
          return decoded['detail'].toString();
        }
      } catch (_) {}
    }
    return 'Connection error ($statusCode). Please try again.';
  }

  @override
  String toString() => userMessage;
}

class EmailAuthResult {
  final String token;
  final UserModel user;

  const EmailAuthResult({required this.token, required this.user});
}

class ApiService {
  /// Optional base URL override used by live full-stack E2E integration tests.
  static String? debugBaseUrlOverride;

  static String get _apiBase => debugBaseUrlOverride ?? baseUrl;

  /// Attaches verified IANA timezone + UTC offset headers so quests unlock at 12:00 AM local midnight.
  static Map<String, String> buildHeaders({
    String? idToken,
    bool jsonContentType = true,
    String? overrideIanaTz,
    int? overrideOffsetMinutes,
  }) {
    final now = DateTime.now();
    final offsetMinutes =
        (overrideOffsetMinutes ?? now.timeZoneOffset.inMinutes).toString();
    final ianaName =
        overrideIanaTz ?? TimezoneHelper.resolveCanonicalIanaTimezone(now);

    final headers = <String, String>{
      'X-Timezone-Offset-Minutes': offsetMinutes,
      'X-Timezone-Name': ianaName,
    };
    if (jsonContentType) {
      headers['Content-Type'] = 'application/json';
    }
    if (idToken != null && idToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $idToken';
    }
    return headers;
  }

  /// Syncs authenticated user profile & optionally merges Guest's first completed wave.
  static Future<UserModel> fetchLoginInfo(
    String idToken, {
    Map<String, dynamic>? guestMerge,
  }) async {
    final uri = Uri.parse('$_apiBase/auth/login');
    final bodyPayload = guestMerge != null
        ? jsonEncode({'guest_merge': guestMerge})
        : null;
    final res = await http
        .post(
          uri,
          headers: buildHeaders(idToken: idToken),
          body: bodyPayload,
        )
        .timeout(apiTimeout);
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
    final Map<String, dynamic> body = res.body.isNotEmpty
        ? Map<String, dynamic>.from(jsonDecode(res.body) as Map)
        : {};
    return UserModel.fromJson(body);
  }

  /// Registers a first-party Email/Password account (+ optional Guest streak merge).
  static Future<EmailAuthResult> registerWithEmail({
    required String email,
    required String password,
    String? displayName,
    Map<String, dynamic>? guestMerge,
  }) async {
    final uri = Uri.parse('$_apiBase/auth/email/register');
    final res = await http
        .post(
          uri,
          headers: buildHeaders(),
          body: jsonEncode({
            'email': email.trim(),
            'password': password,
            if (displayName != null && displayName.trim().isNotEmpty)
              'display_name': displayName.trim(),
            if (guestMerge != null) 'guest_merge': guestMerge,
          }),
        )
        .timeout(apiTimeout);
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
    final map = Map<String, dynamic>.from(jsonDecode(res.body) as Map);
    return EmailAuthResult(
      token: (map['token'] ?? '').toString(),
      user: UserModel.fromJson(Map<String, dynamic>.from(map['user'] as Map)),
    );
  }

  /// Signs in to an existing Email/Password account (+ optional Guest streak merge).
  static Future<EmailAuthResult> loginWithEmail({
    required String email,
    required String password,
    Map<String, dynamic>? guestMerge,
  }) async {
    final uri = Uri.parse('$_apiBase/auth/email/login');
    final res = await http
        .post(
          uri,
          headers: buildHeaders(),
          body: jsonEncode({
            'email': email.trim(),
            'password': password,
            if (guestMerge != null) 'guest_merge': guestMerge,
          }),
        )
        .timeout(apiTimeout);
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
    final map = Map<String, dynamic>.from(jsonDecode(res.body) as Map);
    return EmailAuthResult(
      token: (map['token'] ?? '').toString(),
      user: UserModel.fromJson(Map<String, dynamic>.from(map['user'] as Map)),
    );
  }

  /// Fetches today's edge-cached daily quest pair (`task` + `gentle_task`).
  static Future<TaskModel> fetchTodayQuest({String? idToken}) async {
    final iana = TimezoneHelper.resolveCanonicalIanaTimezone();
    final uri = Uri.parse(
      '$_apiBase/task/today?tz=${Uri.encodeQueryComponent(iana)}',
    );
    final res = await http
        .get(uri, headers: buildHeaders(idToken: idToken))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
    final Map<String, dynamic> body = res.body.isNotEmpty
        ? Map<String, dynamic>.from(jsonDecode(res.body) as Map)
        : {};
    return TaskModel.fromJson(body);
  }

  /// 2-Step Pre-Signed Direct PUT Upload (Cloudflare R2 / S3 / Signed Direct PUT).
  static Future<String> uploadSanitizedMedia({
    required String idToken,
    required Uint8List sanitizedBytes,
    required String mimeType,
  }) async {
    final presignUri = Uri.parse('$_apiBase/media/upload-url');
    final presignRes = await http
        .post(
          presignUri,
          headers: buildHeaders(idToken: idToken),
          body: jsonEncode({
            'content_type': mimeType,
            'content_length': sanitizedBytes.lengthInBytes,
          }),
        )
        .timeout(apiTimeout);
    if (presignRes.statusCode != 200) {
      throw ApiException(presignRes.statusCode, presignRes.body);
    }

    final slot = Map<String, dynamic>.from(jsonDecode(presignRes.body) as Map);
    final uploadUrl = (slot['upload_url'] ?? '').toString();
    final mediaKey = (slot['media_key'] ?? '').toString();
    if (uploadUrl.isEmpty || mediaKey.isEmpty) {
      throw const ApiException(500, '{"detail":"Invalid upload URL slot."}');
    }

    final putRes = await http
        .put(
          Uri.parse(uploadUrl),
          headers: {'Content-Type': mimeType},
          body: sanitizedBytes,
        )
        .timeout(apiTimeout);
    if (putRes.statusCode < 200 || putRes.statusCode >= 300) {
      throw ApiException(putRes.statusCode, putRes.body);
    }
    return mediaKey;
  }

  /// Submits today's daily wave via lightweight idempotent JSON.
  static Future<Map<String, dynamic>> submitTaskV2({
    required String idToken,
    required String idempotencyKey,
    required String reflectionNote,
    String? questDate,
    bool usedGentleSwap = false,
    String? gentleReason,
    String? mediaKey,
    bool shareAnonymously = true,
    String? overrideIanaTz,
    int? overrideOffsetMinutes,
  }) async {
    final uri = Uri.parse('$_apiBase/submit/task');
    final res = await http
        .post(
          uri,
          headers: buildHeaders(
            idToken: idToken,
            overrideIanaTz: overrideIanaTz,
            overrideOffsetMinutes: overrideOffsetMinutes,
          ),
          body: jsonEncode({
            'idempotency_key': idempotencyKey,
            if (questDate != null && questDate.isNotEmpty)
              'quest_date': questDate,
            'used_gentle_swap': usedGentleSwap,
            if (gentleReason != null && gentleReason.isNotEmpty)
              'gentle_reason': gentleReason,
            if (mediaKey != null && mediaKey.isNotEmpty) 'media_key': mediaKey,
            'reflection_note': reflectionNote,
            'share_anonymously': shareAnonymously,
          }),
        )
        .timeout(apiTimeout);

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(res.statusCode, res.body);
    }
    return res.body.isNotEmpty
        ? Map<String, dynamic>.from(jsonDecode(res.body) as Map)
        : {};
  }

  /// Fetches cursor-paginated task submission history.
  static Future<TaskHistoryResponse> fetchTaskHistory(
    String idToken, {
    String? cursor,
    int limit = 20,
  }) async {
    final queryParams = <String, String>{'limit': '$limit'};
    if (cursor != null && cursor.isNotEmpty) {
      queryParams['cursor'] = cursor;
    }
    final uri = Uri.parse(
      '$_apiBase/submit/history',
    ).replace(queryParameters: queryParams);
    final res = await http
        .get(uri, headers: buildHeaders(idToken: idToken))
        .timeout(apiTimeout);
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
    final Map<String, dynamic> body = res.body.isNotEmpty
        ? Map<String, dynamic>.from(jsonDecode(res.body) as Map)
        : {};
    return TaskHistoryResponse.fromJson(body);
  }

  /// Fetches Global Wave Pulse (collective count + 3 moderated anonymous reflections).
  static Future<GlobalWavePulseModel> fetchWavePulse({String? idToken}) async {
    final uri = Uri.parse('$_apiBase/wave/pulse');
    final res = await http
        .get(uri, headers: buildHeaders(idToken: idToken))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
    final map = Map<String, dynamic>.from(jsonDecode(res.body) as Map);
    return GlobalWavePulseModel.fromJson(map);
  }

  static Future<int> sendSilentRipple(
    String reflectionId, {
    String? idToken,
  }) async {
    final uri = Uri.parse('$_apiBase/wave/ripple/$reflectionId');
    final res = await http
        .post(uri, headers: buildHeaders(idToken: idToken))
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
    final map = Map<String, dynamic>.from(jsonDecode(res.body) as Map);
    return (map['ripples_count'] is num)
        ? (map['ripples_count'] as num).toInt()
        : 1;
  }

  static Future<void> reportReflection(
    String reflectionId, {
    String? idToken,
  }) async {
    final uri = Uri.parse('$_apiBase/wave/report/$reflectionId');
    final res = await http
        .post(
          uri,
          headers: buildHeaders(idToken: idToken),
          body: jsonEncode({'reason': 'community_flag'}),
        )
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
  }

  static Future<UserModel> unlockSanctuaryItem({
    required String idToken,
    required String itemType,
    required String itemId,
  }) async {
    final uri = Uri.parse('$_apiBase/sanctuary/unlock');
    final res = await http
        .post(
          uri,
          headers: buildHeaders(idToken: idToken),
          body: jsonEncode({'item_type': itemType, 'item_id': itemId}),
        )
        .timeout(apiTimeout);
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
    return UserModel.fromJson(
      Map<String, dynamic>.from(jsonDecode(res.body) as Map),
    );
  }

  static Future<UserModel> equipSanctuaryItem({
    required String idToken,
    required String itemType,
    String? itemId,
  }) async {
    final uri = Uri.parse('$_apiBase/sanctuary/equip');
    final res = await http
        .post(
          uri,
          headers: buildHeaders(idToken: idToken),
          body: jsonEncode({'item_type': itemType, 'item_id': itemId}),
        )
        .timeout(apiTimeout);
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
    return UserModel.fromJson(
      Map<String, dynamic>.from(jsonDecode(res.body) as Map),
    );
  }

  static Future<void> deleteAccount(String idToken) async {
    final uri = Uri.parse('$_apiBase/auth/account');
    final res = await http
        .delete(uri, headers: buildHeaders(idToken: idToken))
        .timeout(apiTimeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(res.statusCode, res.body);
    }
  }
}

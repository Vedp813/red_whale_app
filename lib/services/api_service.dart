import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/task_model.dart';
import '../models/user_model.dart';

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
    return 'Server error ($statusCode)';
  }

  @override
  String toString() => userMessage;
}

class ApiService {
  /// Builds standard headers including the user's local timezone offset in minutes
  /// so daily tasks unlock right at midnight in the user's local timezone.
  static Map<String, String> buildHeaders({
    String? idToken,
    bool jsonContentType = true,
  }) {
    final offsetMinutes = DateTime.now().timeZoneOffset.inMinutes.toString();
    final headers = <String, String>{
      'X-Timezone-Offset-Minutes': offsetMinutes,
    };
    if (jsonContentType) {
      headers['Content-Type'] = 'application/json';
    }
    if (idToken != null && idToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $idToken';
    }
    return headers;
  }

  /// Fetch login/user info using a Firebase ID token (Bearer) and sync daily task rollover.
  static Future<UserModel> fetchLoginInfo(String idToken) async {
    final uri = Uri.parse('$baseUrl/auth/login');
    final res = await http
        .post(uri, headers: buildHeaders(idToken: idToken))
        .timeout(apiTimeout);
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
    final Map<String, dynamic> body = res.body.isNotEmpty
        ? Map<String, dynamic>.from(jsonDecode(res.body) as Map)
        : {};
    return UserModel.fromJson(body);
  }

  /// Fetch a task by id using bearer token.
  static Future<TaskModel> fetchTask(int id, {String? idToken}) async {
    final uri = Uri.parse('$baseUrl/task/$id');
    final res = await http
        .get(uri, headers: buildHeaders(idToken: idToken))
        .timeout(apiTimeout);
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
    final Map<String, dynamic> body = res.body.isNotEmpty
        ? Map<String, dynamic>.from(jsonDecode(res.body) as Map)
        : {};
    return TaskModel.fromJson(body);
  }

  /// Fetch today's active task status + completed task history in a single request.
  static Future<TaskHistoryResponse> fetchTaskHistory(String idToken) async {
    final uri = Uri.parse('$baseUrl/submit/history');
    final res = await http
        .get(uri, headers: buildHeaders(idToken: idToken))
        .timeout(apiTimeout);
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
    final Map<String, dynamic> body = res.body.isNotEmpty
        ? Map<String, dynamic>.from(jsonDecode(res.body) as Map)
        : {};
    return TaskHistoryResponse.fromJson(body);
  }

  /// Submit today's daily task with optional note and optional image.
  static Future<Map<String, dynamic>> submitTask({
    required String idToken,
    required String msg,
    File? imageFile,
    List<int>? imageBytes,
    String? filename,
  }) async {
    final uri = Uri.parse('$baseUrl/submit/task');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(
      buildHeaders(idToken: idToken, jsonContentType: false),
    );
    request.fields['msg'] = msg;

    if (imageFile != null) {
      final stream = http.ByteStream(imageFile.openRead());
      final length = await imageFile.length();
      final fname = imageFile.path.split(Platform.pathSeparator).last;
      request.files.add(
        http.MultipartFile('image', stream, length, filename: fname),
      );
    } else if (imageBytes != null && imageBytes.isNotEmpty) {
      final fname = filename ?? 'upload.jpg';
      request.files.add(
        http.MultipartFile.fromBytes('image', imageBytes, filename: fname),
      );
    }

    final streamed = await request.send().timeout(apiTimeout);
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(res.statusCode, res.body);
    }

    return res.body.isNotEmpty
        ? Map<String, dynamic>.from(jsonDecode(res.body) as Map)
        : {};
  }

  /// Permanently delete the user's backend profile and submissions.
  static Future<void> deleteAccount(String idToken) async {
    final uri = Uri.parse('$baseUrl/auth/account');
    final res = await http
        .delete(uri, headers: buildHeaders(idToken: idToken))
        .timeout(apiTimeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(res.statusCode, res.body);
    }
  }
}

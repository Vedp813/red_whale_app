import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../models/user_model.dart';
import '../models/task_model.dart';
import '../config.dart';

class ApiException implements Exception {
  final int statusCode;
  final String body;
  ApiException(this.statusCode, this.body);
  @override
  String toString() => 'ApiException($statusCode): $body';
}

class ApiService {
  /// Fetch login/user info using a Firebase ID token (Bearer)
  static Future<UserModel> fetchLoginInfo(String idToken) async {
    final uri = Uri.parse('$baseUrl/auth/login');
    final res = await http.post(uri, headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $idToken',
    });
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
    final Map<String, dynamic> body = res.body.isNotEmpty ? jsonDecode(res.body) : {};
    return UserModel.fromJson(body);
  }

  /// Fetch a task by id using bearer token (if required)
  static Future<TaskModel> fetchTask(int id, {String? idToken}) async {
    final uri = Uri.parse('$baseUrl/task/$id');
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (idToken != null) headers['Authorization'] = 'Bearer $idToken';
    final res = await http.get(uri, headers: headers);
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
    final Map<String, dynamic> body = res.body.isNotEmpty ? jsonDecode(res.body) : {};
    return TaskModel.fromJson(body);
  }

  /// Submit a task message with optional image. Requires Firebase ID token as Bearer.
  /// Returns the parsed JSON response from the server.
  static Future<Map<String, dynamic>> submitTask({
    required String idToken,
    required String msg,
    File? imageFile,
    List<int>? imageBytes,
    String? filename,
  }) async {
    final uri = Uri.parse('$baseUrl/submit-task');

    final request = http.MultipartRequest('POST', uri);
    request.headers['Authorization'] = 'Bearer $idToken';
    request.fields['msg'] = msg;

    if (imageFile != null) {
      final stream = http.ByteStream(imageFile.openRead());
      final length = await imageFile.length();
      final fname = imageFile.path.split(Platform.pathSeparator).last;
      request.files.add(http.MultipartFile('image', stream, length, filename: fname));
    } else if (imageBytes != null && imageBytes.isNotEmpty) {
      final fname = filename ?? 'upload.jpg';
      request.files.add(http.MultipartFile.fromBytes('image', imageBytes, filename: fname, contentType: MediaType('image', 'jpeg')));
    }

    final streamed = await request.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(res.statusCode, res.body);
    }

    final Map<String, dynamic> body = res.body.isNotEmpty ? jsonDecode(res.body) : {};
    return body;
  }
}

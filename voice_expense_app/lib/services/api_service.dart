import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

class ApiException implements Exception {
  final int statusCode;
  const ApiException(this.statusCode);

  @override
  String toString() => switch (statusCode) {
        401 => 'Please sign in again',
        410 => 'That entry was deleted',
        413 => 'That recording is too long',
        502 => "Couldn't understand the recording",
        _ => 'Server error ($statusCode)',
      };
}

class ApiService {
  /// Override per build: flutter run --dart-define=API_URL=https://...
  /// The default works on the iOS simulator, and on an Android phone over USB
  /// after `adb reverse tcp:8000 tcp:8000`.
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  ApiService({http.Client? client, Future<String?> Function()? token})
      : _client = client ?? http.Client(),
        _token = token ?? _firebaseToken;

  final http.Client _client;
  final Future<String?> Function() _token;

  static Future<String?> _firebaseToken() async =>
      FirebaseAuth.instance.currentUser?.getIdToken();

  Future<dynamic> _send(
    http.BaseRequest request, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final token = await _token();
    if (token == null) throw const ApiException(401);
    request.headers['Authorization'] = 'Bearer $token';

    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(timeout);
    if (response.statusCode != 200) throw ApiException(response.statusCode);
    return json.decode(utf8.decode(response.bodyBytes));
  }

  http.Request _json(String method, String path, [Object? body]) {
    final request = http.Request(method, Uri.parse('$baseUrl$path'));
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = json.encode(body);
    }
    return request;
  }

  Future<Map<String, dynamic>> uploadVoice(
    String filePath, {
    required String clientId,
    required DateTime createdAt,
  }) async {
    final request =
        http.MultipartRequest('POST', Uri.parse('$baseUrl/capture/voice'))
          ..fields['client_id'] = clientId
          ..fields['created_at'] = createdAt.toUtc().toIso8601String()
          ..files.add(await http.MultipartFile.fromPath(
            'file',
            filePath,
            contentType: MediaType('audio', 'mp4'),
          ));
    return await _send(request, timeout: const Duration(seconds: 60));
  }

  Future<void> saveExpense(String clientId, Map<String, dynamic> data) =>
      _send(_json('PUT', '/expenses/$clientId', data));

  Future<void> deleteExpense(String clientId) =>
      _send(_json('DELETE', '/expenses/$clientId'));

  Future<List<Map<String, dynamic>>> fetchExpenses() async {
    final data = await _send(_json('GET', '/expenses'));
    return (data['expenses'] as List).cast<Map<String, dynamic>>();
  }

  Future<({Map<String, dynamic>? profile, String? revision})>
      fetchProfile() async {
    final data = await _send(_json('GET', '/profile'));
    return (
      profile: data['profile'] as Map<String, dynamic>?,
      revision: data['revision'] as String?,
    );
  }

  /// Fails with 409 if the server's copy is no longer the one [seen].
  Future<void> saveProfile(Map<String, dynamic> profile, {String? seen}) =>
      _send(_json('PUT', '/profile', {'profile': profile, 'seen': seen}));
}

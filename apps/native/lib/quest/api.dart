import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

typedef Json = Map<String, dynamic>;

class QuestFailure implements Exception {
  const QuestFailure(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final String? code;
}

class QuestApi {
  QuestApi(
    String baseUrl,
    this._client,
    this._readToken,
    this._onSessionExpired,
  ) : _base = Uri.parse(baseUrl);

  final Uri _base;
  final http.Client _client;
  final Future<String?> Function() _readToken;
  final Future<void> Function() _onSessionExpired;

  Uri _uri(String path, [Map<String, String>? query]) =>
      _base.replace(path: '/api/v1/$path', queryParameters: query);

  Future<Json> get(String path, [Map<String, String>? query]) =>
      send('GET', path, query: query);

  Future<Json> send(
    String method,
    String path, {
    Json? body,
    Map<String, String>? query,
    String? retryKey,
  }) {
    final request = http.Request(method, _uri(path, query));
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    if (retryKey != null) request.headers['idempotency-key'] = retryKey;
    return _send(request);
  }

  Future<Json> recognize(XFile image) async {
    final request = http.MultipartRequest('POST', _uri('recognitions'));
    request.fields['consent'] = 'true';
    request.files.add(await http.MultipartFile.fromPath('image', image.path));
    return _send(request);
  }

  Future<Map<String, String>> mediaHeaders() async {
    final token = await _readToken();
    return {if (token != null) 'Authorization': 'Bearer $token'};
  }

  Uri privateMediaUri(String memoryId) => _uri('memories/$memoryId/media');

  Future<Json> _send(http.BaseRequest request) async {
    try {
      request.headers.addAll(await mediaHeaders());
      request.headers['accept'] = 'application/json';
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 28));
      final data = jsonDecode(response.body) as Json;
      if (response.statusCode >= 200 && response.statusCode < 300) return data;
      final error = data['error'] as Json?;
      final code = error?['code'] as String?;
      if (response.statusCode == 401 && code == 'SESSION_EXPIRED') {
        await _onSessionExpired();
      }
      throw QuestFailure(
        error?['message'] as String? ?? 'Permintaan tidak dapat diproses.',
        statusCode: response.statusCode,
        code: code,
      );
    } on TimeoutException {
      throw const QuestFailure('Waktu koneksi habis. Silakan coba lagi.');
    } on http.ClientException {
      throw const QuestFailure('Periksa koneksi lalu coba lagi.');
    } on FormatException {
      throw const QuestFailure('Respons server tidak dapat dibaca. Coba lagi.');
    }
  }
}

List<Json> jsonItems(Json data, [String key = 'items']) =>
    (data[key] as List).cast<Json>();

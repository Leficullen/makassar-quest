import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class AuthUser {
  AuthUser.fromJson(Map<String, dynamic> json)
    : displayName = json['displayName'] as String,
      email = json['email'] as String,
      isMerchant = json['role'] == 'DEMO_MERCHANT',
      isDemo = json['isDemo'] as bool;

  final String displayName;
  final String email;
  final bool isMerchant;
  final bool isDemo;
}

class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.status});

  final String message;
  final int? status;
  bool get sessionUnusable => status == 401 || status == 403;
}

class AuthClient {
  AuthClient(this.baseUrl, this.client, this.storage);

  static const _credentialKey = 'makassar-quest-bearer';
  final String baseUrl;
  final http.Client client;
  final FlutterSecureStorage storage;

  Future<String?> readToken() => storage.read(key: _credentialKey);

  Future<void> forgetSession() => storage.delete(key: _credentialKey);

  Future<AuthUser?> restore() async {
    final token = await storage.read(key: _credentialKey);
    if (token == null) return null;
    try {
      final json = await _request('GET', 'me', token: token);
      return AuthUser.fromJson(json!);
    } on AuthFailure catch (error) {
      if (!error.sessionUnusable) rethrow;
      await storage.delete(key: _credentialKey);
      return null;
    }
  }

  Future<AuthUser> login(
    String email,
    String password, {
    bool merchant = false,
  }) => _start('login', {
    'email': email,
    'password': password,
  }, merchant: merchant);

  Future<AuthUser> register(
    String email,
    String password,
    String displayName,
  ) => _start('register', {
    'email': email,
    'password': password,
    'displayName': displayName,
  });

  Future<AuthUser> google(String idToken) =>
      _start('google', {'idToken': idToken});

  Future<AuthUser> _start(
    String path,
    Map<String, String> body, {
    bool merchant = false,
  }) async {
    final result = (await _request('POST', path, body: body))!;
    final user = AuthUser.fromJson(result['user'] as Map<String, dynamic>);
    final token = result['accessToken'] as String;
    if (merchant && !user.isMerchant) {
      await _request('POST', 'logout', token: token);
      throw const AuthFailure('Akun ini tidak memiliki akses merchant.');
    }
    await storage.write(key: _credentialKey, value: token);
    return user;
  }

  Future<void> logout() async {
    final token = await storage.read(key: _credentialKey);
    if (token != null) {
      try {
        await _request('POST', 'logout', token: token);
      } on AuthFailure catch (error) {
        if (error.status != 401) rethrow;
      }
    }
    await storage.delete(key: _credentialKey);
  }

  Future<Map<String, dynamic>?> _request(
    String method,
    String action, {
    String? token,
    Map<String, String>? body,
  }) async {
    final root = baseUrl.replaceFirst(RegExp(r'/+$'), '');
    final request = http.Request(
      method,
      Uri.parse('$root/api/v1/auth/$action'),
    );
    request.headers['accept'] = 'application/json';
    if (token != null) request.headers['authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final response = await (() async {
      final stream = await client.send(request);
      return http.Response.fromStream(stream);
    })().timeout(const Duration(seconds: 8));

    if (response.statusCode == 204) return null;
    final payload = jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = payload is Map ? payload['error'] : null;
      final message = error is Map ? error['message'] : null;
      throw AuthFailure(
        message is String ? message : 'Permintaan tidak dapat diproses.',
        status: response.statusCode,
      );
    }
    return payload as Map<String, dynamic>;
  }
}

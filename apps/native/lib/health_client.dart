import 'dart:convert';

import 'package:http/http.dart' as http;

class HealthClient {
  HealthClient({required this.baseUrl, required this.client});

  final String baseUrl;
  final http.Client client;

  Future<bool> isReady() async {
    final base = baseUrl.replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base/api/v1/health');
    final response = await client.get(uri).timeout(const Duration(seconds: 5));
    if (response.statusCode != 200) return false;

    final body = jsonDecode(response.body);
    return body is Map && body['status'] == 'ok' && body['db'] == 'up';
  }
}

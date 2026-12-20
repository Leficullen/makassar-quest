import 'dart:typed_data';

import 'package:http/http.dart' as http;

Future<Uint8List> readPlacePhoto(Uri uri) async {
  final response = await http
      .get(uri, headers: {'Cache-Control': 'no-store'})
      .timeout(const Duration(seconds: 8));
  if (response.statusCode != 200) throw StateError('Photo unavailable');
  return response.bodyBytes;
}

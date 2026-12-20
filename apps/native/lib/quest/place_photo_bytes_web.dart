import 'dart:js_interop';
import 'dart:typed_data';

@JS('fetch')
external JSPromise<_Response> _fetch(JSString url, _RequestOptions options);

extension type _RequestOptions._(JSObject _) implements JSObject {
  external factory _RequestOptions({String cache, String credentials});
}

extension type _Response(JSObject _) implements JSObject {
  external bool get ok;
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

Future<Uint8List> readPlacePhoto(Uri uri) async {
  Future<Uint8List> download() async {
    final response = await _fetch(
      uri.toString().toJS,
      _RequestOptions(cache: 'no-store', credentials: 'omit'),
    ).toDart;
    if (!response.ok) throw StateError('Photo unavailable');
    return (await response.arrayBuffer().toDart).toDart.asUint8List();
  }

  return download().timeout(const Duration(seconds: 8));
}

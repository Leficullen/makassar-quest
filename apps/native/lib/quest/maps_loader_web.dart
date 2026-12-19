import 'dart:js_interop';

@JS('makassarLoadMaps')
external JSPromise<JSBoolean> _loadMaps(JSString key);

Future<bool> loadMaps(String key) async {
  if (key.isEmpty) return false;
  try {
    return (await _loadMaps(key.toJS).toDart).toDart;
  } catch (_) {
    return false;
  }
}

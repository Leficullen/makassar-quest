import 'dart:js_interop';

@JS('makassarComputeRoute')
external JSPromise<JSString> _computeRoute(JSString request);

@JS('makassarOpenGoogleMaps')
external JSBoolean _openGoogleMaps(JSNumber latitude, JSNumber longitude);

Future<String> computeRoute(String request) async =>
    (await _computeRoute(request.toJS).toDart).toDart;
bool openGoogleMaps(double latitude, double longitude) =>
    _openGoogleMaps(latitude.toJS, longitude.toJS).toDart;

import 'maps_loader_stub.dart'
    if (dart.library.js_interop) 'maps_loader_web.dart'
    as platform;

const mapsEnabled = bool.fromEnvironment('GOOGLE_MAPS_ENABLED');
const _webMapsKey = String.fromEnvironment('GOOGLE_MAPS_WEB_API_KEY');

bool mapsReady = false;

Future<void> initializeMaps() async {
  mapsReady = mapsEnabled && await platform.loadMaps(_webMapsKey);
}

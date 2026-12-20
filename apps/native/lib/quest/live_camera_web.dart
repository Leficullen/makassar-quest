import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';

@JS('makassarCamera')
external _MakassarCamera? get _cameraBridge;

extension type _MakassarCamera._(JSObject _) implements JSObject {
  external JSObject createView(JSString id);
  external JSPromise<JSBoolean> start(JSString id);
  external JSString capture(JSString id);
  external void stop(JSString id);
  external void dispose(JSString id);
}

int _nextCameraId = 0;

class LiveCameraController {
  LiveCameraController() {
    _id = 'mq-cam-${++_nextCameraId}';
    _viewType = 'makassar-live-camera-$_id';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      final bridge = _cameraBridge;
      if (bridge == null) {
        throw StateError('makassarCamera bridge not initialized');
      }
      return bridge.createView(_id.toJS);
    });
  }

  static bool get supported => _cameraBridge != null;

  late final String _id;
  late final String _viewType;
  bool _disposed = false;

  Future<bool> start() async {
    if (_disposed) return false;
    final bridge = _cameraBridge;
    if (bridge == null) return false;
    try {
      // Wait briefly so the platform view factory creates the <video> element.
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (_disposed) return false;
      return (await bridge.start(_id.toJS).toDart).toDart;
    } catch (_) {
      return false;
    }
  }

  Future<Uint8List?> capture() async {
    if (_disposed) return null;
    final bridge = _cameraBridge;
    if (bridge == null) return null;
    try {
      final base64Data = bridge.capture(_id.toJS).toDart;
      if (base64Data.isEmpty) return null;
      return base64Decode(base64Data);
    } catch (_) {
      return null;
    }
  }

  void stop() {
    if (_disposed) return;
    _cameraBridge?.stop(_id.toJS);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _cameraBridge?.dispose(_id.toJS);
  }

  Widget buildPreview() => HtmlElementView(viewType: _viewType);
}

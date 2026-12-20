import 'dart:typed_data';

import 'package:flutter/widgets.dart';

class LiveCameraController {
  static bool get supported => false;

  Future<bool> start() async => false;

  Future<Uint8List?> capture() async => null;

  void stop() {}

  void dispose() {}

  Widget buildPreview() => const SizedBox.shrink();
}

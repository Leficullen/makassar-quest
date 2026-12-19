import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class MapLabelPoint {
  const MapLabelPoint(this.id, this.position);
  final String id;
  final LatLng position;
}

/// Avoid overlapping labels at low zoom; no location is saved.
Set<String> visibleMapLabelIds(
  List<MapLabelPoint> points,
  double zoom, {
  String? selectedId,
}) {
  if (zoom < 16) return {};
  final ordered = [...points]
    ..sort((a, b) {
      if (a.id == selectedId) return b.id == selectedId ? 0 : -1;
      if (b.id == selectedId) return 1;
      return a.id.compareTo(b.id);
    });
  final spacing = 240 * math.pow(2, 16 - zoom);
  final accepted = <MapLabelPoint>[];
  for (final point in ordered) {
    if (accepted.every(
      (other) =>
          Geolocator.distanceBetween(
            point.position.latitude,
            point.position.longitude,
            other.position.latitude,
            other.position.longitude,
          ) >=
          spacing,
    )) {
      accepted.add(point);
    }
  }
  return accepted.map((point) => point.id).toSet();
}

String localizeRouteWarning(String warning) => switch (warning.trim()) {
  'This route has tolls.' => 'Rute melewati jalan tol.',
  'This route includes a highway.' => 'Rute melewati jalan raya.',
  'This route includes a ferry.' => 'Rute mencakup penyeberangan feri.',
  _ => warning,
};

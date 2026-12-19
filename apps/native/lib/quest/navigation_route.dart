import 'dart:convert';

import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'navigation_route_stub.dart'
    if (dart.library.js_interop) 'navigation_route_web.dart'
    as platform;

class NavigationRoute {
  const NavigationRoute({
    required this.points,
    required this.distanceMeters,
    required this.duration,
    this.warnings = const [],
  });

  final List<LatLng> points;
  final double distanceMeters;
  final Duration duration;
  final List<String> warnings;

  factory NavigationRoute.fromJson(String json) {
    final data = jsonDecode(json) as Map<String, dynamic>;
    final distance = data['distanceMeters'];
    final milliseconds = data['durationMillis'];
    final path = data['path'];
    if (distance is! num ||
        !distance.isFinite ||
        distance < 0 ||
        milliseconds is! num ||
        !milliseconds.isFinite ||
        milliseconds < 0 ||
        path is! List ||
        path.length < 2) {
      throw const FormatException('Rute tidak valid.');
    }
    final points = path
        .map((point) {
          if (point is! Map || point['lat'] is! num || point['lng'] is! num) {
            throw const FormatException('Koordinat rute tidak valid.');
          }
          final lat = (point['lat'] as num).toDouble();
          final lng = (point['lng'] as num).toDouble();
          if (!lat.isFinite ||
              !lng.isFinite ||
              lat.abs() > 90 ||
              lng.abs() > 180) {
            throw const FormatException('Koordinat rute tidak valid.');
          }
          return LatLng(lat, lng);
        })
        .toList(growable: false);
    return NavigationRoute(
      points: points,
      distanceMeters: distance.toDouble(),
      duration: Duration(milliseconds: milliseconds.round()),
      warnings: data['warnings'] is List
          ? (data['warnings'] as List).whereType<String>().toList(
              growable: false,
            )
          : const [],
    );
  }
}

Future<NavigationRoute> computeNavigationRoute(
  LatLng origin,
  LatLng destination,
) async {
  final request = jsonEncode({
    'origin': {'lat': origin.latitude, 'lng': origin.longitude},
    'destination': {'lat': destination.latitude, 'lng': destination.longitude},
  });
  final response = await platform
      .computeRoute(request)
      .timeout(const Duration(seconds: 20));
  return NavigationRoute.fromJson(response);
}

bool openGoogleMaps(LatLng destination) =>
    platform.openGoogleMaps(destination.latitude, destination.longitude);

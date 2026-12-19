import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:better_fullstack_app/quest/navigation_route.dart';

void main() {
  test('route response preserves points, distance and duration', () {
    final route = NavigationRoute.fromJson(
      jsonEncode({
        'path': [
          {'lat': -5.15, 'lng': 119.4},
          {'lat': -5.16, 'lng': 119.42},
        ],
        'distanceMeters': 2100,
        'durationMillis': 360000,
        'warnings': ['Periksa jalur.'],
      }),
    );
    expect(route.points.length, 2);
    expect(route.points.first.latitude, -5.15);
    expect(route.distanceMeters, 2100);
    expect(route.duration, const Duration(minutes: 6));
    expect(route.warnings, ['Periksa jalur.']);
  });

  test('route rejects missing, malformed and out-of-range coordinates', () {
    for (final value in [
      {'path': [], 'distanceMeters': 1, 'durationMillis': 1},
      {
        'path': [
          {'lat': 100, 'lng': 119},
          {'lat': -5, 'lng': 119},
        ],
        'distanceMeters': 1,
        'durationMillis': 1,
      },
      {
        'path': [
          {'lat': -5, 'lng': 119},
          {'lat': -5, 'lng': 119},
        ],
        'distanceMeters': -1,
        'durationMillis': 1,
      },
    ]) {
      expect(
        () => NavigationRoute.fromJson(jsonEncode(value)),
        throwsFormatException,
      );
    }
  });
}

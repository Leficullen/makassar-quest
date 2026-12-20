import 'dart:convert';

import 'package:better_fullstack_app/quest/api.dart';
import 'package:better_fullstack_app/quest/catalog.dart';
import 'package:better_fullstack_app/quest/experience_detail.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  setUp(() => rootBundle.clear());

  for (final eligible in [false, true]) {
    testWidgets('detail respects Places availability ($eligible)', (
      tester,
    ) async {
      const id = 'e5ce7611-c5ec-55d8-854e-4eb2424a348e';
      final listing = <String, dynamic>{
        'id': id,
        'name': 'Coto Paraikatte',
        'category': 'CULINARY',
        'description': 'Tempat kuliner di Makassar',
        'isDemo': false,
        'placesPhotosAvailable': eligible,
        'collectible': {'name': 'Stamp'},
      };
      final paths = <String>[];
      final client = MockClient((request) async {
        paths.add(request.url.path);
        final payload = request.url.path.endsWith('/place-photos')
            ? {'items': []}
            : listing;
        return http.Response(jsonEncode(payload), 200);
      });
      addTearDown(client.close);
      await tester.pumpWidget(
        MaterialApp(
          home: ExperienceDetail(
            api: QuestApi(
              'https://example.test',
              client,
              () async => null,
              () async {},
            ),
            initial: Experience(listing),
            tourist: false,
            capture: (_) {},
            requireLogin: () {},
            next: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.text('Lihat foto Google Maps');
      expect(paths, ['/api/v1/experiences/$id']);
      expect(find.textContaining('Ilustrasi hidangan'), findsOneWidget);
      if (eligible) {
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(paths.last, '/api/v1/experiences/$id/place-photos');
        expect(find.textContaining('Ilustrasi hidangan'), findsOneWidget);
      } else {
        expect(button, findsNothing);
      }
    });
  }
}

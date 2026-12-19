import 'dart:convert';

import 'package:better_fullstack_app/quest/api.dart';
import 'package:better_fullstack_app/quest/catalog.dart';
import 'package:better_fullstack_app/quest/maps_loader.dart' as maps;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets(
    'Peta and Daftar tabs sit above category filters and switch views',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final oldMapsReady = maps.mapsReady;
      maps.mapsReady = true;
      addTearDown(() => maps.mapsReady = oldMapsReady);
      final client = MockClient((request) async {
        final payload = request.url.path.endsWith('/categories')
            ? {
                'items': [
                  {'code': 'CULINARY', 'label': 'Kuliner'},
                ],
              }
            : {'items': []};
        return http.Response(jsonEncode(payload), 200);
      });
      addTearDown(client.close);
      final api = QuestApi(
        'http://localhost:3000',
        client,
        () async => null,
        () async {},
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CatalogScreen(api: api, open: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.text('Peta')).dy,
        lessThan(tester.getTopLeft(find.text('Semua')).dy),
      );
      expect(
        tester.widget<AnimatedAlign>(find.byType(AnimatedAlign)).alignment,
        Alignment.centerLeft,
      );
      await tester.tap(find.text('Daftar'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedAlign>(find.byType(AnimatedAlign)).alignment,
        Alignment.centerRight,
      );
      await tester.tap(find.text('Peta'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedAlign>(find.byType(AnimatedAlign)).alignment,
        Alignment.centerLeft,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

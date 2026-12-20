import 'dart:io';

import 'package:better_fullstack_app/quest/api.dart';
import 'package:better_fullstack_app/quest/place_photo_gallery.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _photo = <String, dynamic>{
  'url': 'https://lh3.googleusercontent.com/test',
  'googleMapsUri': 'https://maps.google.com/',
  'authors': [
    {'displayName': 'Test photographer', 'uri': 'https://maps.google.com/'},
  ],
};

void main() {
  testWidgets('loads only on tap and displays the photo with both credits', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacePhotoGallery(
            load: () async {
              calls++;
              return [_photo];
            },
            readPhoto: (_) async => File(
              'assets/catalog/fort_rotterdam/thumbnail.webp',
            ).readAsBytesSync(),
            fallback: const Text('Ilustrasi'),
          ),
        ),
      ),
    );
    expect(calls, 0);
    expect(find.text('Ilustrasi'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('Lihat foto Google Maps'));
      for (var i = 0; i < 30; i++) {
        await tester.pump();
        if (find.byType(RawImage).evaluate().isNotEmpty) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    expect(calls, 1);
    expect(find.byType(RawImage), findsOneWidget);
    expect(find.text('Google Maps'), findsOneWidget);
    expect(find.text('Test photographer'), findsOneWidget);
    expect(find.text('Ilustrasi'), findsNothing);
  });

  testWidgets('failed request keeps fallback without retrying automatically', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacePhotoGallery(
            load: () async {
              calls++;
              throw const QuestFailure('Unavailable', statusCode: 429);
            },
            fallback: const Text('Ilustrasi'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Lihat foto Google Maps'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('Ilustrasi'), findsOneWidget);
    expect(find.text('Google Maps'), findsNothing);
  });
}

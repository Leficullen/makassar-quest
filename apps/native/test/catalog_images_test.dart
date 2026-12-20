import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:better_fullstack_app/quest/catalog_images.dart';

void main() {
  setUp(() => rootBundle.clear());
  testWidgets('ready category illustrations are labelled', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CatalogImages(
            id: 'e5ce7611-c5ec-55d8-854e-4eb2424a348e',
            fallback: Text('Ikon'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Ilustrasi hidangan'), findsOneWidget);
    expect(find.textContaining('Wikimedia Commons'), findsOneWidget);
  });

  testWidgets('pending-only destinations use category fallback', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CatalogImages(
            id: 'a44f5d35-5bc8-53fe-abfd-8270a965f8c9',
            fallback: Text('Ikon'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ikon'), findsOneWidget);
  });

  testWidgets('verified location photos have gallery and attribution', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CatalogImages(
            id: 'c5b94679-3fe9-5715-bd8e-3b45904efeca',
            fallback: Text('Ikon'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PageView), findsOneWidget);
    expect(find.textContaining('Wikimedia Commons'), findsOneWidget);
    expect(find.textContaining('Ilustrasi'), findsNothing);
  });
}

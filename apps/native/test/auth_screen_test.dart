import 'package:better_fullstack_app/main.dart';
import 'package:better_fullstack_app/quest/launch_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> openAuth(WidgetTester tester) async {
  FlutterSecureStorage.setMockInitialValues({});
  await tester.pumpWidget(const BetterFullstackApp());
  await tester.pump(QuestSplash.minimumDuration);
  await tester.pumpAndSettle();
  final signIn = find.text('Sudah punya akun? Masuk');
  await tester.ensureVisible(signIn);
  await tester.tap(signIn);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('auth roles slide under the same header on a compact screen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await openAuth(tester);

    final header = find.text('Masuk atau daftar');
    final headerPosition = tester.getTopLeft(header);
    final merchant = find.text('Merchant');
    final tourist = find.text('Wisatawan');
    final title = find.text('Masuk sebagai Merchant');

    await tester.tap(merchant);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final slidingPosition = tester.getTopLeft(title).dx;
    await tester.pumpAndSettle();
    expect(slidingPosition, greaterThan(tester.getTopLeft(title).dx));
    expect(tester.getTopLeft(header), headerPosition);

    final submit = find.byKey(const Key('auth-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Masukkan email yang valid.'), findsOneWidget);

    await tester.tap(tourist);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(merchant);
    await tester.pumpAndSettle();
    expect(title, findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.byType(QuestWelcome), findsOneWidget);
  });
}

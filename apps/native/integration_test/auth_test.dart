import 'package:better_fullstack_app/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const touristPassword = String.fromEnvironment('MQ_TOURIST_TEST_PASSWORD');
const merchantPassword = String.fromEnvironment('MQ_MERCHANT_TEST_PASSWORD');

Future<void> waitFor(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  expect(finder, findsOneWidget);
}

Future<void> enterCredentials(
  WidgetTester tester,
  String email,
  String password,
) async {
  await waitFor(tester, find.byKey(const Key('auth-email')));
  final field = find.byKey(const Key('auth-email'));
  await Scrollable.ensureVisible(tester.element(field), alignment: 0.35);
  await tester.pumpAndSettle();
  await tester.enterText(field, email);
  await tester.enterText(find.byKey(const Key('auth-password')), password);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  final submit = find.byKey(const Key('auth-submit'));
  await Scrollable.ensureVisible(tester.element(submit), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(submit);
}

Future<void> skipOnboarding(WidgetTester tester) async {
  final skip = find.text('Lewati');
  await waitFor(tester, skip);
  await tester.tap(skip);
  await tester.pumpAndSettle();
}

Future<void> openSignIn(WidgetTester tester) async {
  final action = find.text('Sudah punya akun? Masuk');
  await waitFor(tester, action);
  await tester.ensureVisible(action);
  await tester.tap(action);
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tourist logs in, restores the stored session and logs out', (
    tester,
  ) async {
    const storage = FlutterSecureStorage();
    await storage.deleteAll();
    addTearDown(storage.deleteAll);
    app.main();
    await openSignIn(tester);

    final emailLogin = find.text('Masuk dengan email');
    await waitFor(tester, emailLogin);
    await tester.ensureVisible(emailLogin);
    await tester.tap(emailLogin);
    await enterCredentials(
      tester,
      'tourist.a@example.invalid',
      touristPassword,
    );
    await skipOnboarding(tester);
    final profile = find.byTooltip('Profil');
    await waitFor(tester, profile);
    await tester.tap(profile);
    await tester.pumpAndSettle();
    await waitFor(tester, find.text('Akun wisatawan'));
    await waitFor(tester, find.textContaining(RegExp(r'dari \d+ stamp')));

    await tester.pumpWidget(const SizedBox.shrink());
    app.main();
    await waitFor(tester, profile);
    await tester.tap(profile);
    await tester.pumpAndSettle();
    await waitFor(tester, find.text('Akun wisatawan'));
    final logout = find.text('Keluar');
    await tester.ensureVisible(logout);
    await tester.tap(logout);
    await waitFor(tester, emailLogin);

    await tester.pumpWidget(const SizedBox.shrink());
    app.main();
    await openSignIn(tester);
    await waitFor(tester, emailLogin);
    expect(find.text('Akun wisatawan'), findsNothing);
  }, skip: touristPassword.isEmpty);

  testWidgets('merchant form rejects tourist and accepts the seeded merchant', (
    tester,
  ) async {
    const storage = FlutterSecureStorage();
    await storage.deleteAll();
    addTearDown(storage.deleteAll);
    app.main();
    await openSignIn(tester);

    final merchantTab = find.text('Merchant');
    await waitFor(tester, merchantTab);
    await tester.tap(merchantTab);
    await enterCredentials(
      tester,
      'tourist.a@example.invalid',
      touristPassword,
    );
    final error = find.byKey(const Key('auth-error'));
    await waitFor(tester, error);
    expect(
      tester.widget<Text>(error).data,
      'Akun ini tidak memiliki akses merchant.',
    );
    await enterCredentials(
      tester,
      'merchant.1@example.invalid',
      merchantPassword,
    );
    await waitFor(tester, find.text('Akun merchant'));
    expect(find.text('SIMULASI'), findsOneWidget);
    await tester.tap(find.text('Keluar'));
    await waitFor(tester, find.text('Masuk dengan email'));
  }, skip: touristPassword.isEmpty || merchantPassword.isEmpty);
}

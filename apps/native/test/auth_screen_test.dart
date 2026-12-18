import 'dart:convert';

import 'package:better_fullstack_app/main.dart';
import 'package:better_fullstack_app/quest/discovery.dart';
import 'package:better_fullstack_app/quest/launch_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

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

    final reveal = find.byTooltip('Tampilkan kata sandi');
    await tester.ensureVisible(reveal);
    await tester.pumpAndSettle();
    await tester.tap(reveal);
    await tester.pumpAndSettle();
    final password = find.descendant(
      of: find.byKey(const Key('auth-password')),
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(password).obscureText, isFalse);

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

  testWidgets('role switch respects the system reduced-motion setting', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await openAuth(tester);

    await tester.tap(find.text('Merchant'));
    await tester.pump();
    final merchant = find.text('Masuk sebagai Merchant');
    expect(merchant, findsOneWidget);
    final position = tester.getTopLeft(merchant);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(merchant), position);
  });

  testWidgets('registration saves onboarding choices before showing Home', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      final path = request.url.path;
      if (path.endsWith('/auth/register')) {
        return http.Response(
          jsonEncode({
            'accessToken': 'tourist-token',
            'user': {
              'displayName': 'Wisatawan',
              'email': 'tourist@example.invalid',
              'role': 'TOURIST',
              'isDemo': false,
            },
          }),
          201,
        );
      }
      if (path.endsWith('/preferences')) {
        expect(request.headers['authorization'], 'Bearer tourist-token');
        return http.Response(
          request.method == 'PUT' ? request.body : jsonEncode(emptyPreferences),
          200,
        );
      }
      return http.Response('{}', 503);
    });

    await http.runWithClient(() async {
      await openAuth(tester);
      Future<void> tapText(String label) async {
        final target = find.text(label).hitTestable().first;
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tapText('Masuk dengan email');
      await tapText('Daftar dengan email');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama'),
        'Alfi',
      );
      await tester.enterText(
        find.byKey(const Key('auth-email')),
        'tourist@example.invalid',
      );
      await tester.enterText(
        find.byKey(const Key('auth-password')),
        'password-demo',
      );
      await tapText('Daftar');
      expect(find.text('Langkah 1 dari 3'), findsOneWidget);
      expect(
        requests.any((request) => request.url.path.endsWith('/discovery')),
        isFalse,
      );
      await tapText('Kuliner');
      await tapText('Lanjut (1 dipilih)');
      expect(find.text('Langkah 2 dari 3'), findsOneWidget);
      await tapText('2–3 hari');
      await tapText('Moderat');
      await tapText('Lanjut');
      expect(find.text('Langkah 3 dari 3'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Langkah 2 dari 3'), findsOneWidget);
      await tapText('Lanjut');
      await tapText('Atur Lokasi Manual');
      await tester.ensureVisible(find.text('Area pilihan'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Area pilihan'),
        'Losari',
      );
      await tapText('Simpan preferensi');

      final saved = requests.singleWhere((request) => request.method == 'PUT');
      expect(jsonDecode(saved.body), {
        ...emptyPreferences,
        'interests': ['CULINARY'],
        'durationMinutes': 4320,
        'budgetMaxIdr': 150000,
        'area': 'Losari',
      });
      expect(find.byTooltip('Profil'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, () => client);
  });

  testWidgets(
    'guest can skip onboarding from step one without a preference write',
    (tester) async {
      Map<String, dynamic>? discovery;
      final client = MockClient((request) async {
        expect(request.url.path, isNot(endsWith('/preferences')));
        if (request.url.path.endsWith('/discovery')) {
          discovery = jsonDecode(request.body) as Map<String, dynamic>;
        }
        return http.Response('{}', 503);
      });

      await http.runWithClient(() async {
        await openAuth(tester);
        final guest = find.text('Lanjut sebagai Tamu');
        await tester.ensureVisible(guest);
        await tester.tap(guest);
        await tester.pumpAndSettle();
        expect(find.text('Langkah 1 dari 3'), findsOneWidget);
        await tester.tap(find.text('Kuliner'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lewati'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Profil'), findsOneWidget);
        expect(discovery?['preferences'], {
          ...emptyPreferences,
          'interests': ['CULINARY'],
        });
      }, () => client);
    },
  );
}

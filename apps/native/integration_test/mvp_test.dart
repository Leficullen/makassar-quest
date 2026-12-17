import 'package:better_fullstack_app/main.dart' as app;
import 'package:better_fullstack_app/quest/components.dart';
import 'package:better_fullstack_app/quest/experience_detail.dart';
import 'package:better_fullstack_app/quest/vouchers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'auth_test.dart'
    show enterCredentials, merchantPassword, touristPassword, waitFor;

const checkinCode = String.fromEnvironment('MQ_COTO_CHECKIN_CODE');

Future<void> tapVisible(WidgetTester tester, Finder target) async {
  await waitFor(tester, target);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> tapCheckIn(WidgetTester tester) async {
  final button = find.text('Masukkan kode check-in');
  final details = find.byType(ExperienceDetail);
  await waitFor(
    tester,
    find.descendant(of: details, matching: find.byType(Scrollable)),
  );
  await tester.scrollUntilVisible(
    button,
    150,
    scrollable: find.descendant(of: details, matching: find.byType(Scrollable)),
  );
  await tapVisible(tester, button);
}

Finder campaignButton(Finder title, String action) => find.descendant(
  of: find.ancestor(of: title, matching: find.byType(QuestCard)),
  matching: find.text(action),
);

Future<void> tapCampaign(
  WidgetTester tester,
  Finder title,
  String action,
) async {
  final list = find.descendant(
    of: find.byType(RewardsScreen),
    matching: find.byType(ListView),
  );
  await waitFor(tester, list);
  final button = campaignButton(title, action);
  await tester.scrollUntilVisible(
    button,
    150,
    scrollable: find.descendant(of: list, matching: find.byType(Scrollable)),
  );
  await tapVisible(tester, button);
}

Future<void> fillCode(WidgetTester tester, String code) async {
  final field = find.widgetWithText(TextField, 'Masukkan kode');
  await waitFor(tester, field);
  await tester.enterText(field, code);
  await tapVisible(tester, find.text('Periksa kode'));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Android guest opens Coto, tourist checks in and claims, merchant redeems',
    (tester) async {
      const storage = FlutterSecureStorage();
      await storage.deleteAll();
      addTearDown(storage.deleteAll);
      app.main();

      await tapVisible(tester, find.text('Lanjut sebagai Tamu'));
      await tapVisible(tester, find.text('Explore').last);
      final search = find.byType(TextField);
      await waitFor(tester, search);
      await tester.enterText(search, 'Coto');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(milliseconds: 400));
      final coto = find.text('Coto Makassar — Pos Kuliner Demo');
      await tapVisible(tester, coto);
      await waitFor(tester, find.text('Detail pengalaman'));
      await tapCheckIn(tester);
      await tapVisible(tester, find.text('Masuk dengan email'));
      await enterCredentials(
        tester,
        'tourist.a@example.invalid',
        touristPassword,
      );
      await waitFor(tester, find.byTooltip('Profil'));

      await tapVisible(tester, find.text('Explore').last);
      await tester.enterText(find.byType(TextField), 'Coto');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(milliseconds: 400));
      await tapVisible(tester, coto);
      await tapCheckIn(tester);
      await fillCode(tester, checkinCode);
      await waitFor(tester, find.text('Kunjungan terverifikasi · SIMULASI'));
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tapVisible(tester, find.text('Rewards'));
      final campaign = find.text('Voucher Demo Pisang Ijo');
      await tapCampaign(tester, campaign, 'Lihat syarat');
      await tapVisible(tester, find.text('Klaim voucher'));
      await tapVisible(tester, find.text('Klaim'));
      await waitFor(tester, find.text('Salin kode'));
      final token = tester
          .widget<SelectableText>(find.byType(SelectableText))
          .data!;
      expect(token, isNotEmpty);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byTooltip('Profil'));
      await tapVisible(tester, find.text('Keluar'));
      await tapVisible(tester, find.text('Merchant'));
      await enterCredentials(
        tester,
        'merchant.1@example.invalid',
        merchantPassword,
      );
      await waitFor(tester, find.text('Akun merchant'));

      await tapVisible(tester, find.text('Input kode manual'));
      await fillCode(tester, token);
      await tapVisible(tester, find.text('Konfirmasi penukaran'));
      await waitFor(tester, find.text('Penukaran berhasil'));
      await tapVisible(tester, find.text('Kembali ke merchant'));
      await tapVisible(tester, find.text('Keluar'));

      await tapVisible(tester, find.text('Masuk dengan email'));
      await enterCredentials(
        tester,
        'tourist.a@example.invalid',
        touristPassword,
      );
      await waitFor(tester, find.byTooltip('Profil'));
      await tapVisible(tester, find.text('Rewards'));
      await tapVisible(tester, find.text('Riwayat'));
      await tapCampaign(tester, campaign, 'Lihat voucher');
      await waitFor(tester, find.text('Voucher'));
      await waitFor(tester, find.text('Ditukar'));
      expect(find.text('Salin kode'), findsNothing);
    },
    skip:
        checkinCode.isEmpty ||
        touristPassword.isEmpty ||
        merchantPassword.isEmpty,
  );
}

import 'dart:convert';
import 'dart:io';

import 'package:better_fullstack_app/main.dart' as app;
import 'package:better_fullstack_app/quest/components.dart';
import 'package:better_fullstack_app/quest/experience_detail.dart';
import 'package:better_fullstack_app/quest/passport.dart';
import 'package:better_fullstack_app/quest/vouchers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'auth_test.dart'
    show
        enterCredentials,
        merchantPassword,
        skipOnboarding,
        touristPassword,
        waitFor;

const checkinCode = String.fromEnvironment('MQ_COTO_CHECKIN_CODE');

Future<void> tapVisible(WidgetTester tester, Finder target) async {
  await waitFor(tester, target);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> scrollAndTap(
  WidgetTester tester,
  Finder view,
  Finder target,
) async {
  final scrollable = find.descendant(
    of: view,
    matching: find.byType(Scrollable),
  );
  await waitFor(tester, scrollable);
  await tester.scrollUntilVisible(target, 150, scrollable: scrollable);
  await tapVisible(tester, target);
}

Future<void> tapCheckIn(WidgetTester tester) => scrollAndTap(
  tester,
  find.byType(ExperienceDetail),
  find.text('Masukkan kode check-in'),
);

class _FixtureGallery extends ImagePickerPlatform {
  _FixtureGallery(this.photo);
  final XFile photo;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    if (source == ImageSource.gallery) return photo;
    throw PlatformException(code: 'camera_access_denied');
  }

  @override
  Future<LostDataResponse> getLostData() async => LostDataResponse.empty();
}

Future<void> useFixtureGallery() async {
  final temp = await Directory.systemTemp.createTemp('mq-android-photo-');
  final photo = await File('${temp.path}/synthetic.png').writeAsBytes(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAIAAACQkWg2AAAACXBIWXMAAAPoAAAD6AG1e1JrAAAAGElEQVQokWPolpMjCTGMapAbDaXu4Zo0ADnvxwEKSYAkAAAAAElFTkSuQmCC',
    ),
  );
  final original = ImagePickerPlatform.instance;
  ImagePickerPlatform.instance = _FixtureGallery(XFile(photo.path));
  addTearDown(() async {
    ImagePickerPlatform.instance = original;
    await temp.delete(recursive: true);
  });
}

Future<void> savePhoto(WidgetTester tester) async {
  await scrollAndTap(
    tester,
    find.byType(ExperienceDetail),
    find.text('Ambil foto untuk stamp'),
  );
  final capture = find.byType(CaptureScreen);
  await tapVisible(tester, find.text('Izinkan Kamera'));
  await waitFor(tester, find.textContaining('Kamera belum diizinkan'));
  await tapVisible(tester, find.text('Pilih dari galeri'));
  await waitFor(tester, find.text('Pratinjau'));
  await scrollAndTap(tester, capture, find.byType(CheckboxListTile));
  await tapVisible(tester, find.text('Identifikasi Pengalaman'));
  await scrollAndTap(
    tester,
    capture,
    find.text('Konfirmasi dan simpan kenangan'),
  );
  await waitFor(tester, find.text('New Discovery!'));
  await tapVisible(tester, find.text('Lihat Passport'));
  await waitFor(tester, find.text('1 dari 12 penemuan'));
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
    'Android Coto journey saves a stamp, verifies a visit, claims and redeems',
    (tester) async {
      const storage = FlutterSecureStorage();
      await storage.deleteAll();
      addTearDown(storage.deleteAll);
      await useFixtureGallery();
      app.main();

      await tapVisible(tester, find.text('Mulai Jelajahi'));
      await tapVisible(tester, find.text('Lanjut sebagai Tamu'));
      await skipOnboarding(tester);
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
      await skipOnboarding(tester);
      await waitFor(tester, find.byTooltip('Profil'));

      await tapVisible(tester, find.text('Explore').last);
      await tester.enterText(find.byType(TextField), 'Coto');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(milliseconds: 400));
      await tapVisible(tester, coto);
      await savePhoto(tester);

      final campaign = find.text('Voucher Demo Pisang Ijo');
      await tapVisible(tester, find.text('Rewards'));
      await tapCampaign(tester, campaign, 'Lihat syarat');
      await waitFor(
        tester,
        find.text('Selesaikan check-in pengalaman yang disyaratkan.'),
      );
      expect(find.text('Klaim voucher'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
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
      await skipOnboarding(tester);
      await waitFor(tester, find.byTooltip('Profil'));
      await tapVisible(tester, find.text('Rewards'));
      await tapVisible(tester, find.text('Riwayat'));
      await tapCampaign(tester, campaign, 'Lihat voucher');
      await waitFor(tester, find.text('Voucher'));
      await waitFor(tester, find.text('Voucher berhasil dipakai!'));
      expect(find.text('Salin kode'), findsNothing);
      await tapVisible(tester, find.text('Lihat Riwayat'));
      await tapCampaign(tester, campaign, 'Lihat voucher');
      await waitFor(tester, find.text('Voucher berhasil dipakai!'));
      await tapVisible(tester, find.text('Lanjut Jelajahi'));
      await waitFor(
        tester,
        find.text('Punya waktu berapa lama? Tanya aku, ya.'),
      );
    },
    skip:
        checkinCode.isEmpty ||
        touristPassword.isEmpty ||
        merchantPassword.isEmpty,
  );
}

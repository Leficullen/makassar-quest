import 'package:better_fullstack_app/main.dart' as app;
import 'package:better_fullstack_app/quest/launch_screens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'auth_test.dart' show waitFor;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('guest opens the app and reaches Express and PostgreSQL', (
    tester,
  ) async {
    app.main();
    await tester.pump();
    expect(find.byType(QuestSplash), findsOneWidget);
    final guest = find.text('Mulai Jelajahi');
    await waitFor(tester, guest);
    await tester.ensureVisible(guest);
    await tester.tap(guest);
    await tester.pumpAndSettle();
    final guestAuth = find.text('Lanjut sebagai Tamu');
    await waitFor(tester, guestAuth);
    await tester.ensureVisible(guestAuth);
    await tester.pumpAndSettle();
    await tester.tap(guestAuth);
    await tester.pumpAndSettle();
    final culinary = find.text('Kuliner');
    await tester.ensureVisible(culinary);
    await tester.tap(culinary);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjut (1 dipilih)'));
    await tester.pumpAndSettle();
    expect(find.text('Kamu siapa?'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Atur Lokasi Manual'));
    await tester.pumpAndSettle();
    final area = find.text('Area pilihan');
    await tester.ensureVisible(area);
    expect(area, findsOneWidget);
    await tester.tap(find.text('Simpan preferensi'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Periksa koneksi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Periksa koneksi'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('Backend terhubung'), findsOneWidget);
  });
}

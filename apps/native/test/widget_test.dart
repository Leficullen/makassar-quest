import 'package:better_fullstack_app/health_client.dart';
import 'package:better_fullstack_app/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('shows the result of a successful readiness check', (
    tester,
  ) async {
    await tester.pumpWidget(BetterFullstackApp(checkHealth: () async => true));
    expect(find.text('Makassar Quest'), findsOneWidget);

    await tester.tap(find.text('Periksa koneksi'));
    await tester.pumpAndSettle();
    expect(find.text('Backend terhubung'), findsOneWidget);
  });

  test('health client interprets a dependency failure', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/v1/health');
      return http.Response('{}', 503);
    });
    addTearDown(client.close);

    final health = HealthClient(
      baseUrl: 'http://127.0.0.1:3000/',
      client: client,
    );
    expect(await health.isReady(), isFalse);
  });
}

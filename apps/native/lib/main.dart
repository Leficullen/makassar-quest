import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'auth_screen.dart';
import 'health_client.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:3000',
);

void main() => runApp(const BetterFullstackApp());

class BetterFullstackApp extends StatelessWidget {
  const BetterFullstackApp({super.key, this.checkHealth});

  final Future<bool> Function()? checkHealth;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Makassar Quest',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff8b1e1e)),
      ),
      home: checkHealth != null
          ? HomePage(checkHealth: checkHealth)
          : AuthScreen(
              baseUrl: apiBaseUrl,
              healthPage: (_) => const HomePage(),
            ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.checkHealth});

  final Future<bool> Function()? checkHealth;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String? status;
  bool checking = false;

  Future<void> _check() async {
    setState(() {
      checking = true;
      status = null;
    });
    final client = http.Client();
    var ready = false;
    try {
      ready =
          await (widget.checkHealth?.call() ??
              HealthClient(baseUrl: apiBaseUrl, client: client).isReady());
    } on Exception {
      ready = false;
    } finally {
      client.close();
    }
    if (!mounted) return;
    setState(() {
      status = ready ? 'Backend terhubung' : 'Backend belum tersedia';
      checking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Makassar Quest',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: checking ? null : _check,
              child: Text(checking ? 'Memeriksa koneksi…' : 'Periksa koneksi'),
            ),
            if (status != null) Text(status!),
          ],
        ),
      ),
    );
  }
}

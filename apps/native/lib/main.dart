import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'auth_screen.dart';
import 'health_client.dart';
import 'quest/components.dart';
import 'quest/mobile_frame.dart';
import 'quest/maps_loader.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:3000',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeMaps();
  runApp(const BetterFullstackApp());
}

class BetterFullstackApp extends StatelessWidget {
  const BetterFullstackApp({super.key, this.checkHealth});

  final Future<bool> Function()? checkHealth;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Makassar Quest',
      debugShowCheckedModeBanner: false,
      builder: (context, child) =>
          MobileFrame(child: child ?? const SizedBox.shrink()),

      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: questMaroon).copyWith(
          primary: questMaroon,
          onPrimary: Colors.white,
          secondaryContainer: const Color(0xfffbe5ab),
          surface: questSurface,
          onSurface: questBrown,
        ),
        scaffoldBackgroundColor: questSurface,
        fontFamily: 'Inter',
        textTheme: const TextTheme(
          headlineLarge: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 32,
            height: 1.25,
            fontWeight: FontWeight.w700,
          ),
          headlineSmall: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 24,
            height: 1.32,
            fontWeight: FontWeight.w700,
          ),
          titleLarge: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 18,
            height: 1.4,
            fontWeight: FontWeight.w600,
          ),
          titleMedium: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 16,
            height: 1.4,
            fontWeight: FontWeight.w600,
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: questSurface,
          foregroundColor: questBrown,
          titleTextStyle: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: questBrown,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: questBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: questBorder),
          ),
        ),
        chipTheme: const ChipThemeData(
          backgroundColor: Colors.white,
          side: BorderSide(color: questBorder),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 48),
            textStyle: const TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 46),
            side: const BorderSide(color: questBrown),
            foregroundColor: questBrown,
            textStyle: const TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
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

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'components.dart';

Future<String?> enterCode(BuildContext context, String label) =>
    showDialog<String>(
      context: context,
      builder: (_) => _CodeDialog(label: label),
    );

class _CodeDialog extends StatefulWidget {
  const _CodeDialog({required this.label});
  final String label;

  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.label),
    content: TextField(
      controller: _code,
      autofocus: true,
      autocorrect: false,
      decoration: const InputDecoration(hintText: 'Masukkan kode'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: () {
          if (_code.text.trim().isNotEmpty) {
            Navigator.pop(context, _code.text.trim());
          }
        },
        child: const Text('Periksa kode'),
      ),
    ],
  );
}

class CodeScanner extends StatefulWidget {
  const CodeScanner({
    super.key,
    required this.title,
    required this.manualLabel,
    this.isDemo = false,
  });
  final String title;
  final String manualLabel;
  final bool isDemo;

  @override
  State<CodeScanner> createState() => _CodeScannerState();
}

class _CodeScannerState extends State<CodeScanner> {
  final _camera = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  bool _done = false;
  bool _manual = false;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _finish(String code) {
    if (_done || _manual || !mounted) return;
    _done = true;
    Navigator.pop(context, code);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: questBrown,
    appBar: AppBar(
      title: Text(widget.title),
      actions: [
        IconButton(
          onPressed: () => _camera.toggleTorch(),
          tooltip: 'Lampu kilat',
          icon: const Icon(Icons.flash_on),
        ),
      ],
    ),
    body: SafeArea(
      minimum: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: MobileScanner(
                controller: _camera,
                onDetect: (capture) {
                  final codes = capture.barcodes
                      .map((item) => item.rawValue)
                      .whereType<String>();
                  if (codes.isNotEmpty) _finish(codes.first);
                },
                errorBuilder: (_, _) => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Kamera tidak tersedia. Gunakan input manual.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (widget.isDemo) ...[
            const Text(
              'SIMULASI',
              textAlign: TextAlign.center,
              style: TextStyle(color: questGold, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
          ],
          const Text(
            'Arahkan kamera ke QR. Kode dipindai saat terbaca.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white),
          ),
          const SizedBox(height: 16),
          FilledButton.tonal(
            onPressed: () async {
              _manual = true;
              final code = await enterCode(context, widget.manualLabel);
              _manual = false;
              if (code != null) _finish(code);
            },
            child: const Text('Input kode manual'),
          ),
        ],
      ),
    ),
  );
}

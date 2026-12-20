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
    backgroundColor: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    title: Text(widget.label),
    content: TextField(
      controller: _code,
      autofocus: true,
      autocorrect: false,
      decoration: const InputDecoration(
        hintText: 'Masukkan kode',
        filled: true,
        fillColor: questSurface,
      ),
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
  bool _torchOn = false;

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

  Future<void> _toggleTorch() async {
    await _camera.toggleTorch();
    if (mounted) setState(() => _torchOn = !_torchOn);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: questBrown,
    body: SafeArea(
      minimum: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top bar matching Figma M3 Scan QR Voucher
          Row(
            children: [
              _CircleIconButton(
                icon: Icons.close,
                tooltip: 'Tutup',
                onTap: () => Navigator.pop(context),
              ),
              Expanded(
                child: Text(
                  widget.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _CircleIconButton(
                icon: _torchOn ? Icons.flash_on : Icons.flash_off,
                tooltip: 'Lampu kilat',
                active: _torchOn,
                onTap: _toggleTorch,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                'Mencari kode QR...',
                style: TextStyle(
                  color: questBrown,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 300,
                  maxHeight: 300,
                ),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: ColoredBox(
                            color: const Color(0xFF331D11),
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
                                  padding: EdgeInsets.all(20),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.qr_code_scanner,
                                        size: 44,
                                        color: questGold,
                                      ),
                                      SizedBox(height: 12),
                                      Text(
                                        'Kamera tidak tersedia.\nGunakan input kode manual di bawah.',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const IgnorePointer(
                        child: CustomPaint(painter: _CornerBracketPainter()),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (widget.isDemo)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text(
                'SIMULASI',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: questGold,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          const Text(
            'Arahkan kamera ke QR voucher di ponsel wisatawan.\nPindai otomatis saat QR terbaca.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFFEADACB), fontSize: 12.5, height: 1.4),
          ),
          const SizedBox(height: 22),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: questBrown,
              minimumSize: const Size.fromHeight(50),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: () async {
              _manual = true;
              final code = await enterCode(context, widget.manualLabel);
              _manual = false;
              if (code != null) _finish(code);
            },
            child: const Text('Input kode manual'),
          ),
          const SizedBox(height: 8),
          const Text(
            'Kamera bermasalah? Ketik kode yang tertera di bawah QR.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFFCBB6A2), fontSize: 11.5),
          ),
        ],
      ),
    ),
  );
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: active ? questGold : Colors.white,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 20, color: questBrown),
      ),
    ),
  );
}

class _CornerBracketPainter extends CustomPainter {
  const _CornerBracketPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = questGold
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    const len = 34.0;
    const r = 10.0;
    final w = size.width;
    final h = size.height;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, r)
        ..quadraticBezierTo(0, 0, r, 0)
        ..lineTo(len, 0),
      paint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(w - len, 0)
        ..lineTo(w - r, 0)
        ..quadraticBezierTo(w, 0, w, r)
        ..lineTo(w, len),
      paint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(0, h - len)
        ..lineTo(0, h - r)
        ..quadraticBezierTo(0, h, r, h)
        ..lineTo(len, h),
      paint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(w - len, h)
        ..lineTo(w - r, h)
        ..quadraticBezierTo(w, h, w, h - r)
        ..lineTo(w, h - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

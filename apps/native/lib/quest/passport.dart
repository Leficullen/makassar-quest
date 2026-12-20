import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'catalog.dart';
import 'components.dart';
import 'live_camera_stub.dart'
    if (dart.library.js_interop) 'live_camera_web.dart';

class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key, required this.api, this.experience});
  final QuestApi api;
  final Experience? experience;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> {
  final _picker = ImagePicker();
  late final LiveCameraController? _camera = LiveCameraController.supported
      ? LiveCameraController()
      : null;
  bool _cameraReady = false;
  bool _cameraStarting = false;
  String? _photoName;
  Uint8List? _preview;
  Json? _recognition;
  List<Experience> _catalog = [];
  List<String> _aiCandidates = [];
  String? _selection;
  bool _consent = false;
  bool _busy = false;
  bool _uploading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _restorePhoto();
    if (_camera != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _preview == null) _startLiveCamera();
      });
    }
  }

  @override
  void dispose() {
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _startLiveCamera() async {
    final camera = _camera;
    if (camera == null || _cameraStarting) return;
    setState(() {
      _cameraStarting = true;
      _error = null;
    });
    final ok = await camera.start();
    if (!mounted) return;
    setState(() {
      _cameraStarting = false;
      _cameraReady = ok;
    });
  }

  Future<void> _captureLiveFrame() async {
    final camera = _camera;
    if (camera == null || !_cameraReady || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final bytes = await camera.capture();
      if (!mounted) return;
      if (bytes == null || bytes.isEmpty) {
        setState(
          () => _error = 'Gagal mengambil gambar dari kamera. Coba lagi.',
        );
        return;
      }
      if (bytes.length > 5 * 1024 * 1024) {
        setState(() => _error = 'Ukuran foto maksimal 5 MB.');
        return;
      }
      camera.stop();
      setState(() {
        _cameraReady = false;
        _photoName = 'capture.jpg';
        _preview = bytes;
        _recognition = null;
        _aiCandidates = [];
        _selection = null;
        _showManualPicker = false;
        _consent = false;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restorePhoto() async {
    if (kIsWeb) return;
    try {
      final response = await _picker.retrieveLostData();
      if (mounted && _preview == null && response.files?.isNotEmpty == true) {
        await _setPhoto(response.files!.first);
      }
    } on Exception {
      if (mounted) {
        setState(
          () => _error = 'Foto sebelumnya tidak tersedia. Pilih foto kembali.',
        );
      }
    }
  }

  Future<void> _pick(ImageSource source) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final photo = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (!mounted || photo == null) return;
      await _setPhoto(photo);
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = switch (error.code) {
          'camera_access_denied' || 'camera_access_restricted' =>
            'Kamera belum diizinkan. Kamu tetap bisa memilih foto dari galeri.',
          _ => 'Foto tidak tersedia. Periksa izin atau pilih dari galeri.',
        };
      });
    } on Exception {
      if (mounted) {
        setState(() => _error = 'Foto tidak tersedia. Pilih foto kembali.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setPhoto(XFile photo) async {
    if (await photo.length() > 5 * 1024 * 1024) {
      if (mounted) setState(() => _error = 'Ukuran foto maksimal 5 MB.');
      return;
    }
    final bytes = await photo.readAsBytes();
    if (!mounted) return;
    _camera?.stop();
    setState(() {
      _cameraReady = false;
      _photoName = photo.name;
      _preview = bytes;
      _recognition = null;
      _aiCandidates = [];
      _selection = null;
      _showManualPicker = false;
      _consent = false;
    });
  }

  Future<void> _upload() async {
    final photoName = _photoName;
    final bytes = _preview;
    if (photoName == null || bytes == null || !_consent) return;
    setState(() {
      _busy = true;
      _uploading = true;
      _error = null;
    });
    try {
      final catalog = jsonItems(
        await widget.api.get('experiences', {'limit': '50'}),
      ).map(Experience.new).toList();
      final result = await widget.api.recognize(
        filename: photoName,
        bytes: bytes,
      );
      final candidates = (result['candidateIds'] as List).cast<String>();
      final openedId = widget.experience?.id;
      String? suggested = candidates.isEmpty
          ? null
          : openedId != null && candidates.contains(openedId)
          ? openedId
          : candidates.first;
      if (!catalog.any((item) => item.id == suggested)) suggested = null;
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _recognition = result;
        _aiCandidates = candidates;
        _selection = suggested;
      });
    } on Exception catch (error) {
      if (mounted) setState(() => _error = failureText(error));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _uploading = false;
        });
      }
    }
  }

  Future<void> _confirm() async {
    final id = _recognition?['id'];
    final selected = _selection;
    if (id == null || selected == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.api.send(
        'POST',
        'recognitions/$id/confirm',
        body: {'experienceId': selected},
      );
      if (mounted) Navigator.pop(context, result);
    } on QuestFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        if (error.code == 'EXPIRED') _recognition = null;
      });
    } on Exception catch (error) {
      if (mounted) setState(() => _error = failureText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _showManualPicker = false;

  void _discardPhoto() {
    setState(() {
      _photoName = null;
      _preview = null;
      _recognition = null;
      _aiCandidates = [];
      _selection = null;
      _showManualPicker = false;
      _consent = false;
      _error = null;
    });
    if (_camera != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _preview == null) _startLiveCamera();
      });
    }
  }

  void _showCaptureHelp() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: questSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: questBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Tips memotret pengalaman',
                style: Theme.of(
                  sheetContext,
                ).textTheme.titleLarge?.copyWith(color: questBrown),
              ),
              const SizedBox(height: 10),
              const Text(
                '• Pastikan makanan, bangunan, atau suvenir berada di tengah bingkai dan cukup terang.\n'
                '• Hindari memotret wajah orang lain untuk menjaga privasi.\n'
                '• Jika kamera bermasalah, kamu bisa memilih foto dari Galeri.',
                style: TextStyle(color: questMuted, fontSize: 13.5, height: 1.5),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(sheetContext),
                child: const Text('Mengerti'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _photoPreview({required double height}) => Container(
    height: height,
    width: double.infinity,
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.25),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
    ),
    clipBehavior: Clip.antiAlias,
    child: Image.memory(
      _preview!,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const Center(
        child: Text(
          'Pratinjau tidak tersedia.',
          style: TextStyle(color: Colors.white),
        ),
      ),
    ),
  );

  Widget _captureEntry() => Scaffold(
    backgroundColor: questBrown,
    appBar: AppBar(
      backgroundColor: questBrown,
      foregroundColor: Colors.white,
      centerTitle: true,
      title: const Text('Capture', style: TextStyle(color: Colors.white)),
      leading: Padding(
        padding: const EdgeInsets.all(8),
        child: Material(
          color: Colors.white,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: IconButton(
            padding: EdgeInsets.zero,
            tooltip: 'Tutup',
            icon: const Icon(Icons.close, color: questBrown, size: 20),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
      ),
    ),
    body: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Column(
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xff3a2315),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    if (_camera != null)
                      Positioned.fill(child: _camera.buildPreview()),
                    if (!_cameraReady)
                      Positioned.fill(
                        child: ColoredBox(
                          color: const Color(0xff5b3723),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_cameraStarting) ...[
                                    const CircularProgressIndicator(
                                      color: questGold,
                                    ),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'Menghubungkan kamera…',
                                      style: TextStyle(
                                        color: questCream,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ] else ...[
                                    Container(
                                      width: 72,
                                      height: 72,
                                      decoration: BoxDecoration(
                                        color: questGold.withValues(
                                          alpha: 0.18,
                                        ),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: questGold.withValues(
                                            alpha: 0.65,
                                          ),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.photo_camera_outlined,
                                        color: questGold,
                                        size: 34,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      widget.experience != null
                                          ? 'Potret ${widget.experience!.name}'
                                          : 'Siap menangkap momen Makassar?',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontFamily: 'Poppins',
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (_camera != null) ...[
                                      const SizedBox(height: 10),
                                      OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: questGold,
                                          side: const BorderSide(
                                            color: questGold,
                                          ),
                                        ),
                                        onPressed: _startLiveCamera,
                                        icon: const Icon(
                                          Icons.videocam_outlined,
                                          size: 18,
                                        ),
                                        label: const Text('Aktifkan Kamera'),
                                      ),
                                    ],
                                  ],
                                  if (_error != null) ...[
                                    const SizedBox(height: 10),
                                    Text(
                                      _error!,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: questGold,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (_cameraReady && widget.experience != null)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 18,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.56),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Potret ${widget.experience!.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    for (final alignment in const [
                      Alignment.topLeft,
                      Alignment.topRight,
                      Alignment.bottomLeft,
                      Alignment.bottomRight,
                    ])
                      Align(
                        alignment: alignment,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: _ViewfinderCorner(alignment: alignment),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Ambil foto makanan, landmark, atau pengalaman lokal yang sedang kamu nikmati.',
              textAlign: TextAlign.center,
              style: TextStyle(color: questCream, fontSize: 12.5, height: 1.4),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _CaptureSideButton(
                  label: 'Galeri',
                  icon: Icons.photo_library_outlined,
                  onTap: _busy ? null : () => _pick(ImageSource.gallery),
                ),
                GestureDetector(
                  onTap: _busy
                      ? null
                      : _cameraReady
                      ? _captureLiveFrame
                      : () => _pick(ImageSource.camera),
                  child: Container(
                    width: 74,
                    height: 74,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                    child: Container(
                      decoration: const BoxDecoration(
                        color: questGold,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.photo_camera_rounded,
                        color: questBrown,
                        size: 30,
                      ),
                    ),
                  ),
                ),
                _CaptureSideButton(
                  label: 'Bantuan',
                  icon: Icons.help_outline_rounded,
                  onTap: _showCaptureHelp,
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Kamera bermasalah? Pilih foto dari galeri.',
              style: TextStyle(color: Colors.white70, fontSize: 11.5),
            ),
            const SizedBox(height: 8),
            const QuestArt('qoqo', width: 46, height: 52),
          ],
        ),
      ),
    ),
  );

  Widget _previewScreen() => Scaffold(
    backgroundColor: questBrown,
    appBar: AppBar(
      backgroundColor: questBrown,
      foregroundColor: Colors.white,
      centerTitle: true,
      title: const Text('Pratinjau', style: TextStyle(color: Colors.white)),
      leading: Padding(
        padding: const EdgeInsets.all(8),
        child: Material(
          color: Colors.white,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: IconButton(
            padding: EdgeInsets.zero,
            tooltip: 'Tutup pratinjau',
            icon: const Icon(Icons.close, color: questBrown, size: 20),
            onPressed: _busy ? null : _discardPhoto,
          ),
        ),
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      children: [
        _photoPreview(height: 310),
        const SizedBox(height: 14),
        const Text(
          'Pastikan objeknya terlihat jelas. Hindari memotret wajah orang lain.',
          textAlign: TextAlign.center,
          style: TextStyle(color: questCream, fontSize: 13, height: 1.4),
        ),
        if (widget.experience?.isDemo == true)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Center(
              child: Text(
                'SIMULASI',
                style: TextStyle(
                  color: questGold,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: questGold, fontSize: 13),
          ),
        ],
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
          ),
          child: CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _consent,
            checkColor: questBrown,
            activeColor: questGold,
            side: const BorderSide(color: Colors.white),
            onChanged: _busy
                ? null
                : (value) => setState(() => _consent = value ?? false),
            title: const Text(
              'Saya setuju foto ini diproses untuk mengenali pengalaman.',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            subtitle: const Text(
              'Foto dapat diproses oleh Gemini. Kenangan privat disimpan setelah konfirmasi.',
              style: TextStyle(color: questCream, fontSize: 11.5),
            ),
          ),
        ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.fromLTRB(20, 8, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton(
            style: FilledButton.styleFrom(
              foregroundColor: questBrown,
              backgroundColor: questGold,
              disabledBackgroundColor: questMuted,
              disabledForegroundColor: Colors.white70,
            ),
            onPressed: _busy || !_consent ? null : _upload,
            child: const Text('Identifikasi Pengalaman'),
          ),
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              foregroundColor: questBrown,
              backgroundColor: Colors.white,
            ),
            onPressed: _busy ? null : _discardPhoto,
            child: const Text('Foto Ulang'),
          ),
          const SizedBox(height: 8),
          const Text(
            'Foto bersifat pribadi dan hanya dipakai untuk mengenali pengalaman.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (_preview == null) return _captureEntry();
    if (!_uploading && _recognition == null) return _previewScreen();
    if (_uploading) {
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 20),
            child: Column(
              children: [
                const Spacer(),
                const QuestArt(
                  'recognition-processing',
                  height: 184,
                  width: 195,
                ),
                const SizedBox(height: 20),
                Text(
                  'Qoqo sedang mencari tahu pengalaman apa yang kamu temukan...',
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.titleMedium?.copyWith(color: questBrown),
                ),
                const SizedBox(height: 14),
                const QuestArt('processing-dots', width: 56, height: 16),
                const SizedBox(height: 22),
                const QuestCard(
                  padding: EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tahukah kamu?',
                        style: TextStyle(
                          color: questMaroon,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Coto Makassar biasa disantap bersama buras atau ketupat dengan kuah rempah khas Sulawesi Selatan.',
                        style: TextStyle(
                          color: questMuted,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text(
                    'Batalkan',
                    style: TextStyle(
                      color: questMaroon,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final selectedItem = _catalog
        .where((item) => item.id == _selection)
        .firstOrNull;
    final aiMatched =
        selectedItem != null && _aiCandidates.contains(selectedItem.id);
    final otherAiMatches = _catalog
        .where(
          (item) =>
              _aiCandidates.contains(item.id) && item.id != selectedItem?.id,
        )
        .toList();
    final showPicker = _showManualPicker || !aiMatched;

    return Scaffold(
      appBar: AppBar(title: const Text('Hasil pengenalan')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _photoPreview(height: 200),
                    const Positioned(
                      right: 8,
                      bottom: -14,
                      child: QuestArt('qoqo', width: 56, height: 64),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (_busy) const LinearProgressIndicator(),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: questMaroon, fontSize: 13),
                    ),
                  ),
                if (selectedItem != null) ...[
                  if (selectedItem.isDemo)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 4),
                      child: SimulationLabel(),
                    ),
                  Text(
                    aiMatched
                        ? 'Kami menemukan ${selectedItem.name}!'
                        : selectedItem.name,
                    style: Theme.of(
                      context,
                    ).textTheme.headlineSmall?.copyWith(color: questBrown),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      categoryLabels[selectedItem.category] ??
                          selectedItem.category,
                      if (selectedItem.collectible['collection'] != null)
                        selectedItem.collectible['collection'] as String,
                    ].join(' · '),
                    style: const TextStyle(
                      color: questMaroon,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    selectedItem.description,
                    style: const TextStyle(
                      color: questBrown,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 14),
                  QuestCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        QuestStampArt(
                          category: selectedItem.category,
                          isCoto: selectedItem.isCoto,
                          size: 52,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Stamp yang bisa kamu dapat',
                                style: TextStyle(
                                  color: questMuted,
                                  fontSize: 11.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                selectedItem.collectible['name'] as String? ??
                                    selectedItem.name,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(color: questBrown),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (otherAiMatches.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Kandidat lain yang mirip:',
                      style: TextStyle(
                        color: questMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final alt in otherAiMatches)
                          ActionChip(
                            label: Text(
                              alt.name,
                              style: const TextStyle(
                                color: questBrown,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: questBorder),
                            shape: const StadiumBorder(),
                            onPressed: _busy
                                ? null
                                : () => setState(() => _selection = alt.id),
                          ),
                      ],
                    ),
                  ],
                ] else ...[
                  Text(
                    'Objek belum dikenali di katalog',
                    style: Theme.of(
                      context,
                    ).textTheme.titleLarge?.copyWith(color: questBrown),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Qoqo tidak menemukan makanan, landmark, atau oleh-oleh Makassar yang cocok pada foto ini. Coba foto ulang objeknya lebih dekat, atau pilih secara manual di bawah.',
                    style: TextStyle(
                      color: questMuted,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                ],
                if (showPicker) ...[
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: _selection,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Pilih pengalaman secara manual',
                    ),
                    items: [
                      for (final item in _catalog)
                        DropdownMenuItem(
                          value: item.id,
                          child: Text(
                            item.isDemo ? '${item.name} · SIMULASI' : item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _selection = value),
                  ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'Hasil pengenalan AI bisa keliru. Periksa dulu sebelum menyimpan.',
                  style: TextStyle(color: questMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: questSurface,
              border: Border(top: BorderSide(color: questBorder)),
            ),
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    onPressed: _busy || _selection == null ? null : _confirm,
                    child: const Text('Simpan ke Passport'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () {
                            if (aiMatched && !_showManualPicker) {
                              setState(() => _showManualPicker = true);
                            } else {
                              _discardPhoto();
                            }
                          },
                    child: Text(
                      aiMatched && !_showManualPicker
                          ? 'Bukan Ini'
                          : 'Foto Ulang',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewfinderCorner extends StatelessWidget {
  const _ViewfinderCorner({required this.alignment});

  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final top = alignment.y < 0;
    final left = alignment.x < 0;
    return SizedBox(
      width: 24,
      height: 24,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: top
                ? const BorderSide(color: questGold, width: 3)
                : BorderSide.none,
            bottom: !top
                ? const BorderSide(color: questGold, width: 3)
                : BorderSide.none,
            left: left
                ? const BorderSide(color: questGold, width: 3)
                : BorderSide.none,
            right: !left
                ? const BorderSide(color: questGold, width: 3)
                : BorderSide.none,
          ),
        ),
      ),
    );
  }
}

class _CaptureSideButton extends StatelessWidget {
  const _CaptureSideButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Material(
        color: Colors.white,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(icon, color: questBrown, size: 22),
          ),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        label,
        style: const TextStyle(
          color: questCream,
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
      ),
    ],
  );
}

class PassportScreen extends StatefulWidget {
  const PassportScreen({
    super.key,
    required this.api,
    required this.displayName,
    required this.explore,
  });

  final QuestApi api;
  final String displayName;
  final VoidCallback explore;

  @override
  State<PassportScreen> createState() => _PassportScreenState();
}

class _PassportScreenState extends State<PassportScreen> {
  late Future<(Json, List<Experience>)> _passport = _load();
  String? _collection;

  Future<(Json, List<Experience>)> _load() async {
    final responses = await Future.wait([
      widget.api.get('passport'),
      widget.api.get('experiences', {'limit': '50'}),
    ]);
    return (
      responses.first,
      jsonItems(responses.last).map(Experience.new).toList(),
    );
  }

  void _refresh() => setState(() {
    _passport = _load();
  });

  @override
  Widget build(BuildContext context) => RemoteContent(
    future: _passport,
    retry: _refresh,
    builder: (result) {
      final (passport, catalog) = result;
      final stamps = {
        for (final row in jsonItems(passport, 'stamps'))
          row['collectibleId'] as String: row,
      };
      final count = passport['collectedCount'] as int;
      final total = passport['totalCollectibles'] as int;
      if (count == 0) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 36, 24, 24),
          children: [
            const QuestFeedback(
              art: 'empty-passport',
              title: 'Paspormu masih kosong',
              message:
                  'Temukan satu pengalaman lokal untuk mengisi halaman pertama.',
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: widget.explore,
              child: const Text('Mulai Jelajahi'),
            ),
          ],
        );
      }

      final groups = <String, List<Experience>>{};
      for (final item in catalog) {
        groups
            .putIfAbsent(item.collectible['collection'] as String, () => [])
            .add(item);
      }
      return RefreshIndicator(
        onRefresh: () async {
          _refresh();
          try {
            await _passport;
          } on Exception {
            /* RemoteContent shows the error. */
          }
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: questMaroon,
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [
                  BoxShadow(color: Color(0xff631212), offset: Offset(0, 4)),
                ],
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: questGold.withValues(alpha: 0.45),
                    width: 1.2,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PASPOR PENJELAJAH',
                            style: TextStyle(
                              color: questGold,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Text(
                            'Level: Penjelajah Makassar',
                            style: TextStyle(color: questCream, fontSize: 12),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            '$count dari $total penemuan',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: total == 0
                                  ? 0
                                  : (count / total).clamp(0.0, 1.0),
                              minHeight: 7,
                              backgroundColor: Colors.black.withValues(
                                alpha: 0.28,
                              ),
                              color: questGold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const QuestArt('qoqo-passport', width: 92, height: 104),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                side: const BorderSide(color: questBorder),
              ),
              onPressed: widget.explore,
              child: const Text('Lanjut Jelajahi'),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final group in <String?>[null, ...groups.keys])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        selected: _collection == group,
                        showCheckmark: true,
                        checkmarkColor: questGold,
                        selectedColor: questMaroon,
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: _collection == group
                              ? questMaroon
                              : questBorder,
                        ),
                        shape: const StadiumBorder(),
                        label: Text(
                          group ?? 'Semua',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _collection == group
                                ? Colors.white
                                : questBrown,
                          ),
                        ),
                        onSelected: (_) => setState(() => _collection = group),
                      ),
                    ),
                ],
              ),
            ),
            for (final group in groups.entries.where(
              (row) => _collection == null || row.key == _collection,
            )) ...[
              const SizedBox(height: 18),
              Text(
                group.key,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(color: questBrown),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final tileWidth = (constraints.maxWidth - 24) / 3;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 16,
                    children: [
                      for (final item in group.value)
                        SizedBox(
                          width: tileWidth,
                          child: _StampTile(
                            item: item,
                            stamp: stamps[item.collectible['id']],
                            open: (stamp) => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => _StampDetail(
                                  api: widget.api,
                                  stamp: stamp,
                                  item: item,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      );
    },
  );
}

class _StampTile extends StatelessWidget {
  const _StampTile({
    required this.item,
    required this.stamp,
    required this.open,
  });
  final Experience item;
  final Json? stamp;
  final ValueChanged<Json> open;

  @override
  Widget build(BuildContext context) {
    final collected = stamp;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: collected == null ? null : () => open(collected),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            QuestStampArt(
              category: item.category,
              isCoto: item.isCoto,
              locked: collected == null,
              size: 72,
            ),
            const SizedBox(height: 6),
            Text(
              item.collectible['name'] as String,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: collected == null ? questMuted : questBrown,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              collected == null ? 'Belum terbuka' : 'Terkoleksi',
              style: TextStyle(
                color: collected == null ? questMuted : questMaroon,
                fontSize: 11,
                fontWeight: collected == null
                    ? FontWeight.w400
                    : FontWeight.w600,
              ),
            ),
            if (item.isDemo)
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: SimulationLabel(),
              ),
          ],
        ),
      ),
    );
  }
}

class _StampDetail extends StatefulWidget {
  const _StampDetail({
    required this.api,
    required this.stamp,
    required this.item,
  });
  final QuestApi api;
  final Json stamp;
  final Experience item;

  @override
  State<_StampDetail> createState() => _StampDetailState();
}

class _StampDetailState extends State<_StampDetail> {
  late Future<Json> _data = _load();

  Future<Json> _load() =>
      widget.api.get('passport/stamps/${widget.stamp['id']}');

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detail stamp')),
    body: RemoteContent(
      future: _data,
      retry: () => setState(() {
        _data = _load();
      }),
      builder: (data) {
        final memories = jsonItems(data, 'memories');
        final verified = data['isVerifiedVisit'] == true;
        final collection = widget.item.collectible['collection'] as String?;

        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      QuestStampArt(
                        category: widget.item.category,
                        isCoto: widget.item.isCoto,
                        size: 96,
                      ),
                      const SizedBox(width: 8),
                      const QuestArt('qoqo', width: 52, height: 60),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (widget.item.isDemo)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 4),
                        child: SimulationLabel(),
                      ),
                    ),
                  Text(
                    widget.stamp['name'] as String,
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.headlineSmall?.copyWith(color: questBrown),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      ?collection,
                      verified
                          ? 'Kunjungan terverifikasi'
                          : 'Kunjungan belum diverifikasi',
                    ].join(' · '),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: questMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  QuestCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (memories.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: _MemoryPhoto(
                              key: ValueKey(memories.first['id']),
                              api: widget.api,
                              memoryId: memories.first['id'] as String,
                            ),
                          )
                        else
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: ExperienceHeroIllustration(
                              category: widget.item.category,
                              height: 160,
                            ),
                          ),
                        const SizedBox(height: 14),
                        const Text(
                          'Cerita',
                          style: TextStyle(
                            color: questMaroon,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.item.description,
                          style: const TextStyle(
                            color: questBrown,
                            fontSize: 13.5,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Tempat: ${widget.item.name}${widget.item.area != null ? ' (${widget.item.area})' : ''}',
                          style: const TextStyle(
                            color: questMuted,
                            fontSize: 12.5,
                          ),
                        ),
                        if (memories.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            '${displayWita(memories.first['capturedAt'] as String)} · ${memories.first['source'] == 'AI' ? 'Dikenali Qoqo' : 'Dipilih manual'}',
                            style: const TextStyle(
                              color: questMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (memories.length > 1) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Kenangan lainnya (${memories.length - 1})',
                      style: Theme.of(
                        context,
                      ).textTheme.titleMedium?.copyWith(color: questBrown),
                    ),
                    for (final memory in memories.skip(1))
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: QuestCard(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: _MemoryPhoto(
                                  key: ValueKey(memory['id']),
                                  api: widget.api,
                                  memoryId: memory['id'] as String,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${displayWita(memory['capturedAt'] as String)} · ${memory['source'] == 'AI' ? 'Dikenali Qoqo' : 'Dipilih manual'}',
                                style: const TextStyle(
                                  color: questMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            Container(
              decoration: const BoxDecoration(
                color: questSurface,
                border: Border(top: BorderSide(color: questBorder)),
              ),
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                child: FilledButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('Tutup'),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _MemoryPhoto extends StatefulWidget {
  const _MemoryPhoto({super.key, required this.api, required this.memoryId});
  final QuestApi api;
  final String memoryId;

  @override
  State<_MemoryPhoto> createState() => _MemoryPhotoState();
}

class _MemoryPhotoState extends State<_MemoryPhoto> {
  late Future<Uint8List> _photo = _load();

  Future<Uint8List> _load() => widget.api.privatePhoto(widget.memoryId);

  @override
  Widget build(BuildContext context) => RemoteContent(
    future: _photo,
    retry: () => setState(() {
      _photo = _load();
    }),
    builder: (bytes) => Image.memory(bytes, height: 180, fit: BoxFit.contain),
  );
}

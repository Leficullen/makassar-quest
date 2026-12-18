import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'catalog.dart';
import 'components.dart';

class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key, required this.api, this.experience});
  final QuestApi api;
  final Experience? experience;

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> {
  final _picker = ImagePicker();
  XFile? _photo;
  Uint8List? _preview;
  Json? _recognition;
  List<Experience> _catalog = [];
  String? _selection;
  bool _consent = false;
  bool _busy = false;
  bool _uploading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _restorePhoto();
  }

  Future<void> _restorePhoto() async {
    if (kIsWeb) return;
    try {
      final response = await _picker.retrieveLostData();
      if (mounted && _photo == null && response.files?.isNotEmpty == true) {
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
    setState(() {
      _photo = photo;
      _preview = bytes;
      _recognition = null;
      _selection = null;
      _consent = false;
    });
  }

  Future<void> _upload() async {
    final photo = _photo;
    final bytes = _preview;
    if (photo == null || bytes == null || !_consent) return;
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
        filename: photo.name,
        bytes: bytes,
      );
      final candidates = (result['candidateIds'] as List).cast<String>();
      String? suggested = widget.experience?.id;
      if (candidates.isNotEmpty) suggested = candidates.first;
      if (!catalog.any((item) => item.id == suggested)) suggested = null;
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _recognition = result;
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

  void _discardPhoto() => setState(() {
    _photo = null;
    _preview = null;
    _consent = false;
    _error = null;
  });

  Widget _photoPreview({required double height}) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: Image.memory(
        _preview!,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) =>
            const Center(child: Text('Pratinjau tidak tersedia.')),
      ),
    ),
  );

  Widget _captureEntry() => Scaffold(
    appBar: AppBar(title: const Text('Capture')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 16),
      children: [
        const QuestFeedback(
          art: 'camera-permission',
          title: 'Izinkan kamera',
          message: 'Kamera hanya dipakai saat kamu memotret pengalaman.',
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          Text(_error!, textAlign: TextAlign.center),
        ],
      ],
    ),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton(
            onPressed: _busy ? null : () => _pick(ImageSource.camera),
            child: const Text('Izinkan Kamera'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : () => _pick(ImageSource.gallery),
            child: const Text('Pilih dari galeri'),
          ),
        ],
      ),
    ),
  );

  Widget _previewScreen() => Scaffold(
    backgroundColor: questBrown,
    appBar: AppBar(
      backgroundColor: questBrown,
      foregroundColor: Colors.white,
      title: const Text('Pratinjau', style: TextStyle(color: Colors.white)),
      leading: IconButton(
        tooltip: 'Tutup pratinjau',
        icon: const Icon(Icons.close),
        onPressed: _busy ? null : _discardPhoto,
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _photoPreview(height: 320),
        const SizedBox(height: 12),
        const Text(
          'Pastikan objeknya terlihat jelas. Hindari memotret wajah orang lain.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white),
        ),
        if (widget.experience?.isDemo == true)
          const Center(
            child: Text('SIMULASI', style: TextStyle(color: questGold)),
          ),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: questGold)),
        CheckboxListTile(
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
            style: TextStyle(color: Colors.white),
          ),
          subtitle: const Text(
            'Foto dapat diproses oleh Gemini. Kenangan privat disimpan setelah konfirmasi.',
            style: TextStyle(color: questCream),
          ),
        ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton(
            style: FilledButton.styleFrom(
              foregroundColor: questBrown,
              backgroundColor: questGold,
              disabledBackgroundColor: questMuted,
              disabledForegroundColor: Colors.white,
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
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (_photo == null) return _captureEntry();
    if (!_uploading && _recognition == null) return _previewScreen();
    return Scaffold(
      appBar: AppBar(
        title: Text(_uploading ? 'Memproses foto' : 'Hasil pengenalan'),
      ),
      body: _uploading
          ? ListView(
              padding: const EdgeInsets.fromLTRB(24, 44, 24, 24),
              children: const [
                QuestFeedback(
                  art: 'recognition-processing',
                  title: 'Qoqo sedang mencari tahu',
                  message:
                      'Kami sedang memeriksa pengalaman yang cocok dengan fotomu.',
                ),
                SizedBox(height: 20),
                QuestArt('processing-dots', width: 60, height: 18),
              ],
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (widget.experience?.isDemo == true) const SimulationLabel(),
                if (widget.experience != null) Text(widget.experience!.name),
                _photoPreview(height: 280),
                const SizedBox(height: 16),
                if (_busy) const LinearProgressIndicator(),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: questMaroon),
                    ),
                  ),
                Text(_recognition!['message'] as String),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _selection,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Pilih pengalaman',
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
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _busy || _selection == null ? null : _confirm,
                  child: const Text('Konfirmasi dan simpan kenangan'),
                ),
                TextButton(
                  onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                  child: const Text('Ganti foto'),
                ),
              ],
            ),
    );
  }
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: questMaroon,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: DefaultTextStyle(
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('PASPOR PENJELAJAH'),
                          Text(
                            widget.displayName,
                            style: const TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text('$count dari $total penemuan'),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: total == 0
                                ? 0
                                : (count / total).clamp(0.0, 1.0),
                            color: questGold,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const QuestArt('qoqo-passport', width: 98, height: 110),
                ],
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: widget.explore,
              child: const Text('Lanjut jelajahi'),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final group in <String?>[null, ...groups.keys])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        selected: _collection == group,
                        label: Text(group ?? 'Semua'),
                        onSelected: (_) => setState(() => _collection = group),
                      ),
                    ),
                ],
              ),
            ),
            for (final group in groups.entries.where(
              (row) => _collection == null || row.key == _collection,
            )) ...[
              const SizedBox(height: 16),
              Text(group.key, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final item in group.value)
                    _StampTile(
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
                ],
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
    return SizedBox(
      width: 105,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: collected == null ? null : () => open(collected),
        child: Column(
          children: [
            if (item.isCoto && collected != null)
              const QuestArt('coto-stamp', width: 72, height: 72)
            else
              CircleAvatar(
                radius: 36,
                backgroundColor: collected == null
                    ? questCream
                    : const Color(0xfffbe5ab),
                child: Icon(
                  collected == null
                      ? Icons.lock_outline
                      : Icons.verified_outlined,
                  size: 33,
                  color: questBrown,
                ),
              ),
            Text(
              item.collectible['name'] as String,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              collected == null ? 'Belum terbuka' : 'Terkoleksi',
              style: const TextStyle(fontSize: 12),
            ),
            if (item.isDemo) const SimulationLabel(),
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
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.item.isDemo) const SimulationLabel(),
            Text(
              widget.stamp['name'] as String,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(
              data['isVerifiedVisit'] == true
                  ? 'Kunjungan terverifikasi'
                  : 'Kunjungan belum diverifikasi',
            ),
            for (final memory in jsonItems(data, 'memories'))
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: QuestCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _MemoryPhoto(
                        key: ValueKey(memory['id']),
                        api: widget.api,
                        memoryId: memory['id'] as String,
                      ),
                      Text(displayWita(memory['capturedAt'] as String)),
                      Text(
                        memory['source'] == 'AI'
                            ? 'Dikenali Qoqo'
                            : 'Dipilih manual',
                      ),
                    ],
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

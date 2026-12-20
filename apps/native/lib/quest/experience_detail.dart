import 'package:flutter/material.dart';

import 'api.dart';
import 'catalog.dart';
import 'catalog_images.dart';
import 'code_scan.dart';
import 'components.dart';

class ExperienceDetail extends StatefulWidget {
  const ExperienceDetail({
    super.key,
    required this.api,
    required this.initial,
    required this.tourist,
    required this.capture,
    required this.requireLogin,
    required this.next,
    this.reason,
  });

  final QuestApi api;
  final Experience initial;
  final bool tourist;
  final ValueChanged<Experience> capture;
  final VoidCallback requireLogin;
  final VoidCallback next;
  final String? reason;

  @override
  State<ExperienceDetail> createState() => _ExperienceDetailState();
}

class _ExperienceDetailState extends State<ExperienceDetail> {
  bool _checking = false;
  bool _verified = false;
  late Future<Experience> _experience = _load();
  late Future<bool> _visit = _readVisit();

  Future<Experience> _load() async {
    try {
      return Experience(
        await widget.api.get('experiences/${widget.initial.id}'),
      );
    } on QuestFailure catch (error) {
      if (error.statusCode == null) return widget.initial;
      rethrow;
    }
  }

  Future<bool> _readVisit() async {
    if (!widget.tourist) return false;
    final visits = jsonItems(await widget.api.get('check-ins/me'));
    return visits.any((row) => row['experienceId'] == widget.initial.id);
  }

  Future<void> _checkIn(Experience item, {bool scan = false}) async {
    if (!widget.tourist) return widget.requireLogin();
    final code = scan
        ? await Navigator.push<String>(
            context,
            MaterialPageRoute(
              builder: (_) => CodeScanner(
                title: 'Scan QR check-in',
                manualLabel: 'Kode check-in',
                isDemo: item.isDemo,
              ),
            ),
          )
        : await enterCode(context, 'Kode check-in');
    if (code == null || !mounted) return;
    setState(() => _checking = true);
    try {
      await widget.api.send(
        'POST',
        'check-ins/verify',
        body: {'experienceId': item.id, 'code': code},
      );
      if (mounted) {
        setState(() => _verified = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              item.isDemo
                  ? 'Kunjungan terverifikasi · SIMULASI'
                  : 'Kunjungan terverifikasi',
            ),
          ),
        );
      }
    } on Exception catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detail pengalaman')),
    body: RemoteContent(
      future: _experience,
      retry: () => setState(() {
        _experience = _load();
      }),
      builder: (item) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          if (!item.isCoto)
            CatalogImages(
              id: item.id,
              fallback: ExperienceCategoryIcon(category: item.category),
              loadPlaces: item.data['placesPhotosAvailable'] == true
                  ? () async => jsonItems(
                      await widget.api.get(
                        'experiences/${item.id}/place-photos',
                      ),
                    )
                  : null,
            ),
          if (item.isCoto)
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const SizedBox(
                    width: double.infinity,
                    height: 200,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xffffdaa1), Color(0xff315583)],
                        ),
                      ),
                    ),
                  ),
                  const Positioned.fill(child: QuestArt('losari')),
                  const QuestArt('coto-detail', height: 165),
                ],
              ),
            ),
          const SizedBox(height: 12),
          if (item.isDemo) const SimulationLabel(),
          Text(
            categoryLabels[item.category] ?? item.category,
            style: const TextStyle(color: questMaroon),
          ),
          Text(item.name, style: Theme.of(context).textTheme.headlineSmall),
          if (item.area != null) Text(item.area!),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: questMaroon,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(item.price)),
              const QuestArt('clock', width: 22, height: 22),
              const SizedBox(width: 8),
              Expanded(child: Text(item.durationText)),
            ],
          ),
          const SizedBox(height: 16),
          Text(item.description),
          if (item.provenance?['entityType'] == 'INDEPENDENT_BUSINESS')
            const Text(
              'Informasi tempat; belum terafiliasi dengan Makassar Quest.',
            ),
          if (item.provenance != null)
            const Text(
              'Informasi lokasi dan harga perlu diverifikasi kembali.',
            ),
          if (item.provenance?['coordinatePrecision'] == 'island_centroid')
            const Text(
              'Lokasi perkiraan pulau; perjalanan memerlukan penyeberangan.',
            ),
          if (widget.reason != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: questBlue,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text('Kenapa untukmu\n${widget.reason}'),
            ),
          ],
          const SizedBox(height: 16),
          QuestCard(
            child: Row(
              children: [
                if (item.isCoto)
                  const QuestArt('coto-stamp', width: 58, height: 58)
                else
                  const Icon(Icons.auto_awesome_outlined, color: questMaroon),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${item.collectible['name']}\n${item.collectible['collection']}',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () =>
                widget.tourist ? widget.capture(item) : widget.requireLogin(),
            child: const Text('Ambil foto untuk stamp'),
          ),
          if (_verified) ...[
            Text(
              item.isDemo
                  ? 'Kunjungan terverifikasi · SIMULASI'
                  : 'Kunjungan terverifikasi',
            ),
            TextButton(
              onPressed: widget.next,
              child: const Text('Penemuan berikutnya'),
            ),
          ] else ...[
            RemoteContent(
              future: _visit,
              retry: () => setState(() {
                _visit = _readVisit();
              }),
              builder: (verified) => verified
                  ? Text(
                      item.isDemo
                          ? 'Kunjungan terverifikasi · SIMULASI'
                          : 'Kunjungan terverifikasi',
                    )
                  : const SizedBox.shrink(),
            ),
            if (item.isDemo) ...[
              OutlinedButton(
                onPressed: _checking ? null : () => _checkIn(item),
                child: Text(
                  _checking ? 'Memverifikasi…' : 'Masukkan kode check-in',
                ),
              ),
              TextButton(
                onPressed: _checking ? null : () => _checkIn(item, scan: true),
                child: const Text('Scan QR check-in'),
              ),
            ],
          ],
        ],
      ),
    ),
  );
}

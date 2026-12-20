import 'package:flutter/material.dart';

import 'api.dart';
import 'catalog.dart';
import 'catalog_images.dart';
import 'code_scan.dart';
import 'components.dart';
import 'navigation_route.dart';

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
      builder: (item) {
        final notices = <String>[
          if (item.provenance?['entityType'] == 'INDEPENDENT_BUSINESS')
            'Informasi tempat; belum terafiliasi dengan Makassar Quest.',
          if (item.provenance != null)
            'Informasi lokasi dan harga perlu diverifikasi kembali.',
          if (item.provenance?['coordinatePrecision'] == 'island_centroid')
            'Lokasi perkiraan pulau; perjalanan memerlukan penyeberangan.',
        ];
        final collectibleName = item.collectible['name']?.toString() ?? '';
        final collectibleCollection =
            item.collectible['collection']?.toString();

        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                children: [
                  if (!item.isCoto)
                    CatalogImages(
                      id: item.id,
                      fallback: Container(
                        height: 168,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: questCream,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: questBorder),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: ExperienceCategoryIcon(
                                  category: item.category,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              categoryLabels[item.category] ?? item.category,
                              style: const TextStyle(
                                color: questMuted,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      loadPlaces: item.data['placesPhotosAvailable'] == true
                          ? () async => jsonItems(
                              await widget.api.get(
                                'experiences/${item.id}/place-photos',
                              ),
                            )
                          : null,
                    ),
                  if (item.isCoto)
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: questBorder),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0xffdec9ac),
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const SizedBox(
                            width: double.infinity,
                            height: 210,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0xffffdaa1),
                                    Color(0xff315583),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const Positioned.fill(child: QuestArt('losari')),
                          const QuestArt('coto-detail', height: 165),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: questCream,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: questBorder),
                        ),
                        child: Text(
                          categoryLabels[item.category] ?? item.category,
                          style: const TextStyle(
                            color: questMaroon,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (item.isDemo)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: questMaroon.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const SimulationLabel(),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    item.name,
                    style: Theme.of(
                      context,
                    ).textTheme.headlineSmall?.copyWith(color: questBrown),
                  ),
                  if (item.area != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: questMuted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            item.area!,
                            style: const TextStyle(
                              color: questMuted,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _InfoStatTile(
                          icon: const Icon(
                            Icons.account_balance_wallet_outlined,
                            size: 18,
                            color: questMaroon,
                          ),
                          label: 'Biaya',
                          value: item.price == 'Belum diketahui'
                              ? 'Cek di lokasi'
                              : item.price,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: _InfoStatTile(
                          icon: Icon(
                            Icons.schedule_outlined,
                            size: 18,
                            color: questMaroon,
                          ),
                          label: 'Jam buka',
                          value: 'Belum terverifikasi',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _InfoStatTile(
                          icon: const QuestArt('clock', width: 18, height: 18),
                          label: 'Durasi',
                          value: item.durationText,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _InfoStatTile(
                          icon: const Icon(
                            Icons.near_me_outlined,
                            size: 18,
                            color: questMaroon,
                          ),
                          label: 'Jarak',
                          value: item.location != null
                              ? 'Titik perkiraan'
                              : 'Belum diketahui',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    item.description,
                    style: const TextStyle(
                      color: questBrown,
                      fontSize: 14.5,
                      height: 1.55,
                    ),
                  ),
                  if (notices.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: questCream.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: questBorder),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 1),
                            child: Icon(
                              Icons.info_outline,
                              size: 16,
                              color: questMuted,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (var i = 0; i < notices.length; i++) ...[
                                  if (i > 0) const SizedBox(height: 4),
                                  Text(
                                    notices[i],
                                    style: const TextStyle(
                                      color: questMuted,
                                      fontSize: 12.5,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (widget.reason != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: questBlue,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xffc3d8ec)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.8),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.auto_awesome,
                              size: 16,
                              color: Color(0xff2b5a84),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Kenapa untukmu',
                                  style: TextStyle(
                                    color: Color(0xff2b5a84),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.reason!,
                                  style: const TextStyle(
                                    color: questBrown,
                                    fontSize: 13.5,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  QuestCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        if (item.isCoto)
                          const QuestArt('coto-stamp', width: 54, height: 54)
                        else
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: questCream,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: questBorder),
                            ),
                            child: const Icon(
                              Icons.auto_awesome_outlined,
                              color: questMaroon,
                              size: 24,
                            ),
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'STAMP PASPOR',
                                style: TextStyle(
                                  color: questMaroon,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.7,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                collectibleName,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(color: questBrown),
                              ),
                              if (collectibleCollection != null &&
                                  collectibleCollection.isNotEmpty)
                                Text(
                                  collectibleCollection,
                                  style: const TextStyle(
                                    color: questMuted,
                                    fontSize: 13,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_verified) ...[
                    const SizedBox(height: 14),
                    _VerifiedBanner(isDemo: item.isDemo),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: widget.next,
                        child: const Text('Penemuan berikutnya'),
                      ),
                    ),
                  ] else ...[
                    RemoteContent(
                      future: _visit,
                      retry: () => setState(() {
                        _visit = _readVisit();
                      }),
                      builder: (verified) => verified
                          ? Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: _VerifiedBanner(isDemo: item.isDemo),
                            )
                          : const SizedBox.shrink(),
                    ),
                    if (item.isDemo) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: _checking ? null : () => _checkIn(item),
                          child: Text(
                            _checking
                                ? 'Memverifikasi…'
                                : 'Masukkan kode check-in',
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton.icon(
                          onPressed: _checking
                              ? null
                              : () => _checkIn(item, scan: true),
                          icon: const Icon(Icons.qr_code_scanner, size: 18),
                          label: const Text('Scan QR check-in'),
                        ),
                      ),
                    ],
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
                minimum: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed: () => widget.tourist
                          ? widget.capture(item)
                          : widget.requireLogin(),
                      icon: const Icon(Icons.photo_camera_outlined, size: 19),
                      label: const Text('Ambil foto untuk stamp'),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (item.location != null) ...[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                if (!openGoogleMaps(item.location!)) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Izinkan pop-up untuk membuka Google Maps.',
                                      ),
                                    ),
                                  );
                                }
                              },
                              child: const Text('Arahkan Saya'),
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.of(context).maybePop(),
                            child: const Text('Pengalaman Lain'),
                          ),
                        ),
                      ],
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

class _InfoStatTile extends StatelessWidget {
  const _InfoStatTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final Widget icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: questBorder),
    ),
    child: Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: const BoxDecoration(
            color: questCream,
            shape: BoxShape.circle,
          ),
          child: Center(child: icon),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: questMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: questBrown,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _VerifiedBanner extends StatelessWidget {
  const _VerifiedBanner({required this.isDemo});

  final bool isDemo;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0xffe8f5e9),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xffb7dfb9)),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(
          Icons.verified_outlined,
          size: 18,
          color: Color(0xff2e7d32),
        ),
        const SizedBox(width: 8),
        Text(
          isDemo
              ? 'Kunjungan terverifikasi · SIMULASI'
              : 'Kunjungan terverifikasi',
          style: const TextStyle(
            color: Color(0xff2e7d32),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

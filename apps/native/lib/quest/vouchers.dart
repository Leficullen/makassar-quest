import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'api.dart';
import 'components.dart';

String newRequestKey() {
  final random = Random.secure();
  return List.generate(
    24,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

const rewardStatus = {
  'LOCKED': 'Terkunci',
  'ELIGIBLE': 'Tersedia',
  'CLAIMED': 'Diklaim',
  'REDEEMED': 'Sudah digunakan',
  'EXPIRED': 'Kedaluwarsa',
};

const rewardReasons = {
  'NOT_LOGGED_IN': 'Masuk untuk melihat kelayakan voucher.',
  'VISIT_REQUIRED': 'Selesaikan check-in pengalaman yang disyaratkan.',
  'NOT_STARTED': 'Kampanye belum mulai.',
  'QUOTA_EXHAUSTED': 'Kuota habis.',
  'INACTIVE': 'Kampanye tidak aktif.',
};

/// Picks the most fitting Makassar Quest SVG artwork for a reward or voucher.
String rewardArtFor(String title, [String merchantName = '']) {
  final text = '$title $merchantName'.toLowerCase();
  if (text.contains('pisang') || text.contains('camilan')) {
    return 'pisang-reward';
  }
  if (text.contains('bingkisan') ||
      text.contains('oleh') ||
      text.contains('souvenir') ||
      text.contains('pasar') ||
      text.contains('arunika')) {
    return 'interest-market';
  }
  if (text.contains('kriya') ||
      text.contains('miniatur') ||
      text.contains('phinisi') ||
      text.contains('tenun') ||
      text.contains('layar') ||
      text.contains('qalontara')) {
    return 'interest-culture';
  }
  if (text.contains('coto') ||
      text.contains('kopi') ||
      text.contains('kuliner') ||
      text.contains('jalangkote') ||
      text.contains('buras') ||
      text.contains('markisa') ||
      text.contains('pesisir')) {
    return 'interest-food';
  }
  if (text.contains('benteng') ||
      text.contains('sejarah') ||
      text.contains('rotterdam')) {
    return 'interest-heritage';
  }
  return 'pisang-reward';
}

class RewardsScreen extends StatefulWidget {
  const RewardsScreen({
    super.key,
    required this.api,
    required this.tourist,
    required this.requireLogin,
    required this.continueExploring,
  });
  final QuestApi api;
  final bool tourist;
  final VoidCallback requireLogin;
  final VoidCallback continueExploring;

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  int _section = 0;
  late Future<List<Json>> _items = _load();

  Future<List<Json>> _load() =>
      widget.api.get(_section == 0 ? 'rewards' : 'vouchers').then(jsonItems);

  void _reload() => setState(() {
    _items = _load();
  });

  void _switchSection(int id) {
    if (id != 0 && !widget.tourist) {
      widget.requireLogin();
      return;
    }
    if (_section == id) return;
    setState(() {
      _section = id;
      _items = _load();
    });
  }

  Future<void> _open(Json row) async {
    final destination = await Navigator.push<_VoucherDestination>(
      context,
      MaterialPageRoute<_VoucherDestination>(
        builder: (_) => _section == 0
            ? _CampaignDetail(
                api: widget.api,
                id: row['id'] as String,
                tourist: widget.tourist,
                requireLogin: widget.requireLogin,
              )
            : VoucherDetail(api: widget.api, id: row['id'] as String),
      ),
    );
    if (!mounted) return;
    switch (destination) {
      case _VoucherDestination.home:
        widget.continueExploring();
      case _VoucherDestination.history:
        _section = 2;
        _reload();
      case null:
        _reload();
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
        child: _SegmentedTabs(
          selected: _section,
          labels: const ['Explore', 'Voucher Saya', 'Riwayat'],
          onSelect: _switchSection,
        ),
      ),
      Expanded(
        child: RemoteContent(
          future: _items,
          retry: _reload,
          builder: (rows) {
            final items = rows
                .where(
                  (row) =>
                      _section == 0 ||
                      ((_section == 1) == (row['status'] == 'CLAIMED')),
                )
                .toList();
            final showQoqoTip = _section == 1 && items.isNotEmpty;
            final showFooter = _section == 0 && items.isNotEmpty;
            final extraCount = (showQoqoTip ? 1 : 0) + (showFooter ? 1 : 0);
            return RefreshIndicator(
              onRefresh: () async {
                _reload();
                await _items.catchError((Object _) => <Json>[]);
              },
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: items.isEmpty ? 1 : items.length + extraCount,
                itemBuilder: (_, index) {
                  if (items.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: QuestFeedback(
                        art: 'empty-rewards',
                        title: _section == 0
                            ? 'Belum ada reward'
                            : _section == 1
                            ? 'Belum ada voucher aktif'
                            : 'Belum ada riwayat voucher',
                        message: _section == 0
                            ? 'Reward muncul saat ada merchant yang berpartisipasi.'
                            : _section == 1
                            ? 'Klaim reward dari tab Explore untuk menampilkan QR voucher di sini.'
                            : 'Voucher yang sudah dipakai atau kedaluwarsa akan tercatat di sini.',
                      ),
                    );
                  }
                  if (index == items.length) {
                    if (showQoqoTip) return const _QoqoVoucherTip();
                    if (showFooter) {
                      return const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text(
                          'Semua merchant dan nilai reward simulasi tidak berlaku di bisnis nyata.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: questMuted),
                        ),
                      );
                    }
                  }
                  final item = items[index];
                  return _RewardCard(
                    data: item,
                    section: _section,
                    onTap: () => _open(item),
                  );
                },
                separatorBuilder: (_, _) => const SizedBox(height: 12),
              ),
            );
          },
        ),
      ),
    ],
  );
}

class _SegmentedTabs extends StatelessWidget {
  const _SegmentedTabs({
    required this.selected,
    required this.labels,
    required this.onSelect,
  });

  final int selected;
  final List<String> labels;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Container(
    height: 44,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: questCream,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: questBorder),
    ),
    child: Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected == i ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: selected == i
                      ? const [
                          BoxShadow(
                            color: Color(0x184A2B1A),
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  labels[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected == i
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: selected == i ? questBrown : questMuted,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _QoqoVoucherTip extends StatelessWidget {
  const _QoqoVoucherTip();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const QuestArt('qoqo', width: 56, height: 56),
        const SizedBox(width: 10),
        Expanded(
          child: QuestCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: const Text(
              'Tunjukkan QR ke kasir saat membayar, ya.',
              style: TextStyle(
                fontSize: 13,
                color: questBrown,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _StatusStyle {
  const _StatusStyle({
    required this.label,
    required this.bg,
    required this.fg,
    required this.icon,
  });

  final String label;
  final Color bg;
  final Color fg;
  final IconData icon;
}

_StatusStyle _statusStyleFor(Json data) {
  final status = data['status'] as String? ?? 'LOCKED';
  final lockedReasons = (data['lockedReasons'] as List?) ?? const [];
  if (status == 'ELIGIBLE') {
    return const _StatusStyle(
      label: 'Tersedia',
      bg: Color(0xFFE3F6EB),
      fg: Color(0xFF1B7A46),
      icon: Icons.check_circle_outline,
    );
  }
  if (status == 'CLAIMED') {
    return const _StatusStyle(
      label: 'Diklaim',
      bg: questBlue,
      fg: Color(0xFF1F5A8C),
      icon: Icons.confirmation_number_outlined,
    );
  }
  if (status == 'REDEEMED') {
    return const _StatusStyle(
      label: 'Sudah digunakan',
      bg: Color(0xFFF2ECE4),
      fg: questMuted,
      icon: Icons.check_circle_outline,
    );
  }
  if (status == 'EXPIRED') {
    return const _StatusStyle(
      label: 'Kedaluwarsa',
      bg: Color(0xFFFDE8E8),
      fg: questMaroon,
      icon: Icons.schedule,
    );
  }
  if (lockedReasons.contains('QUOTA_EXHAUSTED')) {
    return const _StatusStyle(
      label: 'Kuota habis',
      bg: Color(0xFFFEF3D6),
      fg: Color(0xFF9A6700),
      icon: Icons.hourglass_empty,
    );
  }
  return const _StatusStyle(
    label: 'Terkunci',
    bg: Color(0xFFF2ECE4),
    fg: questMuted,
    icon: Icons.lock_outline,
  );
}

class _RewardCard extends StatelessWidget {
  const _RewardCard({required this.data, required this.section, this.onTap});

  final Json data;
  final int section;
  final VoidCallback? onTap;

  String _subtitleText() {
    final status = data['status'] as String? ?? '';
    final lockedReasons = (data['lockedReasons'] as List?) ?? const [];
    if (status == 'REDEEMED' && data['redeemedAt'] is String) {
      return 'Dipakai ${displayWita(data['redeemedAt'] as String)}';
    }
    if (status == 'EXPIRED' && data['expiresAt'] is String) {
      return 'Berakhir ${displayWita(data['expiresAt'] as String)}';
    }
    if (status == 'CLAIMED' && data['expiresAt'] is String) {
      return 'Berlaku s.d. ${displayWita(data['expiresAt'] as String)}';
    }
    if (lockedReasons.contains('QUOTA_EXHAUSTED')) {
      return 'Kuota habis';
    }
    if (data['endsAt'] is String) {
      final minSpend = data['minSpendIdr'] as int?;
      final date = displayWita(data['endsAt'] as String);
      return minSpend != null
          ? 'Min. ${rupiah(minSpend)} · s.d. $date'
          : 'Berlaku s.d. $date';
    }
    return '';
  }

  Widget _buildActionButton() {
    final status = data['status'] as String? ?? 'LOCKED';
    final lockedReasons = (data['lockedReasons'] as List?) ?? const [];
    final isQuotaOut =
        status == 'LOCKED' && lockedReasons.contains('QUOTA_EXHAUSTED');

    const compactPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 8);
    const compactSize = Size(0, 36);

    if (status == 'CLAIMED') {
      return FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: questGold,
          foregroundColor: questBrown,
          minimumSize: compactSize,
          padding: compactPadding,
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        child: const Text('Tampilkan QR'),
      );
    }
    if (status == 'ELIGIBLE' && section == 0) {
      return FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: questMaroon,
          foregroundColor: Colors.white,
          minimumSize: compactSize,
          padding: compactPadding,
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        child: const Text('Klaim'),
      );
    }
    if (status == 'REDEEMED' || status == 'EXPIRED' || isQuotaOut) {
      final label = status == 'REDEEMED'
          ? 'Terpakai'
          : status == 'EXPIRED'
          ? 'Kedaluwarsa'
          : 'Habis';
      return GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFECE6DE),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: questMuted,
            ),
          ),
        ),
      );
    }
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: questBrown,
        side: const BorderSide(color: questBorder, width: 1.4),
        minimumSize: compactSize,
        padding: compactPadding,
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      child: const Text('Lihat syarat'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = data['title'] as String;
    final merchantName = data['merchantName'] as String;
    final subtitle = _subtitleText();
    final style = _statusStyleFor(data);
    final art = rewardArtFor(title, merchantName);

    return GestureDetector(
      onTap: onTap,
      child: QuestCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: questSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: questBorder),
                  ),
                  alignment: Alignment.center,
                  child: QuestArt(art, width: 46, height: 46),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (data['isDemo'] == true)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 2),
                          child: SimulationLabel(),
                        ),
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontSize: 15, height: 1.25),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        merchantName,
                        style: const TextStyle(
                          fontSize: 13,
                          color: questMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: questMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: style.bg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(style.icon, size: 14, color: style.fg),
                      const SizedBox(width: 5),
                      Text(
                        style.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: style.fg,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (onTap != null) _buildActionButton(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CampaignDetail extends StatefulWidget {
  const _CampaignDetail({
    required this.api,
    required this.id,
    required this.tourist,
    required this.requireLogin,
  });
  final QuestApi api;
  final String id;
  final bool tourist;
  final VoidCallback requireLogin;

  @override
  State<_CampaignDetail> createState() => _CampaignDetailState();
}

class _CampaignDetailState extends State<_CampaignDetail> {
  late Future<(Json, List<Json>)> _data = _load();
  final _retryKey = newRequestKey();
  bool _claiming = false;

  Future<(Json, List<Json>)> _load() async {
    final responses = await Future.wait([
      widget.api.get('rewards/${widget.id}'),
      widget.api.get('experiences', {'limit': '50'}),
    ]);
    return (responses.first, jsonItems(responses.last));
  }

  void _refresh() => setState(() {
    _data = _load();
  });

  Future<void> _showVoucher(String id) async {
    final destination = await Navigator.push<_VoucherDestination>(
      context,
      MaterialPageRoute<_VoucherDestination>(
        builder: (_) => VoucherDetail(api: widget.api, id: id),
      ),
    );
    if (!mounted) return;
    if (destination != null) {
      Navigator.pop(context, destination);
    } else {
      _refresh();
    }
  }

  Future<void> _claim(Json data) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => _ClaimConfirmSheet(data: data),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _claiming = true);
    try {
      final voucher = await widget.api.send(
        'POST',
        'rewards/${widget.id}/claim',
        retryKey: _retryKey,
      );
      if (mounted) await _showVoucher(voucher['id'] as String);
    } on QuestFailure catch (error) {
      if (!mounted) return;
      showFailure(context, error);
      if (error.statusCode != null && error.statusCode! < 500) _refresh();
    } on Exception catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  Widget _buildBottomBar(Json data) {
    final Widget button;
    if (data['voucherId'] != null) {
      button = FilledButton(
        onPressed: () => _showVoucher(data['voucherId'] as String),
        child: const Text('Lihat Voucher'),
      );
    } else if (!widget.tourist) {
      button = FilledButton(
        onPressed: widget.requireLogin,
        child: const Text('Masuk untuk Klaim'),
      );
    } else if (data['status'] == 'ELIGIBLE') {
      button = FilledButton(
        onPressed: _claiming ? null : () => _claim(data),
        child: Text(_claiming ? 'Mengklaim…' : 'Klaim Voucher'),
      );
    } else {
      final lockedReasons = (data['lockedReasons'] as List?) ?? const [];
      final label = lockedReasons.contains('QUOTA_EXHAUSTED')
          ? 'Kuota Habis'
          : data['status'] == 'EXPIRED'
          ? 'Voucher Kedaluwarsa'
          : 'Selesaikan Syarat Kunjungan';
      button = FilledButton(onPressed: null, child: Text(label));
    }

    return Container(
      decoration: const BoxDecoration(
        color: questSurface,
        border: Border(top: BorderSide(color: questBorder)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: button,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detail reward')),
    body: RemoteContent(
      future: _data,
      retry: _refresh,
      builder: (result) {
        final (data, experiences) = result;
        final title = data['title'] as String;
        final merchantName = data['merchantName'] as String;
        final art = rewardArtFor(title, merchantName);
        final required = (data['requiredExperienceIds'] as List).cast<String>();
        final missing = (data['missingExperienceIds'] as List).cast<String>();
        final lockedReasons = (data['lockedReasons'] as List).cast<String>();
        final experienceNames = {
          for (final row in experiences)
            row['id'] as String: row['name'] as String,
        };
        final discountPercent = data['discountPercent'] as int;
        final minSpendIdr = data['minSpendIdr'] as int;
        final quotaRemaining = data['quotaRemaining'] as int;
        final quotaTotal = data['quotaTotal'] as int;
        final endsAt = displayWita(data['endsAt'] as String);

        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  // Pastel gold hero banner matching Figma 20 Reward Detail
                  Container(
                    height: 156,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBE5AB),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFEED38E)),
                    ),
                    child: Stack(
                      children: [
                        Center(child: QuestArt(art, height: 112)),
                        if (data['isDemo'] == true)
                          Positioned(
                            top: 12,
                            left: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const SimulationLabel(),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    style: Theme.of(
                      context,
                    ).textTheme.headlineSmall?.copyWith(height: 1.25),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    merchantName,
                    style: const TextStyle(
                      fontSize: 14,
                      color: questMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  QuestCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Column(
                      children: [
                        _DetailRow('Nilai', 'Diskon $discountPercent%'),
                        const Divider(height: 16, color: questBorder),
                        _DetailRow('Min. belanja', rupiah(minSpendIdr)),
                        const Divider(height: 16, color: questBorder),
                        _DetailRow(
                          'Sisa kuota',
                          '$quotaRemaining dari $quotaTotal',
                        ),
                        const Divider(height: 16, color: questBorder),
                        _DetailRow('Berlaku', 'Sampai $endsAt'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final id in required)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Icon(
                            missing.contains(id)
                                ? Icons.radio_button_unchecked
                                : Icons.check_circle,
                            size: 18,
                            color: missing.contains(id)
                                ? questMuted
                                : questGold,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              missing.contains(id)
                                  ? 'Perlu check-in: ${experienceNames[id] ?? 'Pengalaman katalog'}'
                                  : 'Syarat terpenuhi: ${experienceNames[id] ?? 'Pengalaman katalog'}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: missing.contains(id)
                                    ? FontWeight.w500
                                    : FontWeight.w600,
                                color: missing.contains(id)
                                    ? questMuted
                                    : questBrown,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final reason in lockedReasons)
                    if (rewardReasons[reason] != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          rewardReasons[reason]!,
                          style: const TextStyle(
                            fontSize: 13,
                            color: questMaroon,
                          ),
                        ),
                      ),
                  const SizedBox(height: 12),
                  Text(
                    'Syarat & ketentuan',
                    style: Theme.of(
                      context,
                    ).textTheme.titleSmall?.copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    data['isDemo'] == true
                        ? '1 voucher per akun. Tidak bisa digabung promo lain. Tidak bisa diuangkan. Voucher simulasi hanya untuk demo dan tidak berlaku di bisnis nyata.'
                        : '1 voucher per akun. Tidak bisa digabung promo lain. Tidak bisa diuangkan. Perlu akun untuk klaim.',
                    style: const TextStyle(
                      fontSize: 13,
                      color: questMuted,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            _buildBottomBar(data),
          ],
        );
      },
    ),
  );
}

class _ClaimConfirmSheet extends StatelessWidget {
  const _ClaimConfirmSheet({required this.data});

  final Json data;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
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
          const SizedBox(height: 20),
          const Center(
            child: QuestArt('voucher-diskon', width: 82, height: 58),
          ),
          const SizedBox(height: 14),
          Text(
            data['isDemo'] == true
                ? 'Klaim voucher simulasi ini?'
                : 'Klaim voucher ini?',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 18),
          _DetailRow('Merchant', data['merchantName'] as String),
          const SizedBox(height: 10),
          _DetailRow('Nilai', 'Diskon ${data['discountPercent']}%'),
          const SizedBox(height: 10),
          _DetailRow(
            'Berlaku',
            'Sampai ${displayWita(data['endsAt'] as String)}',
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ya, Klaim'),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
        ],
      ),
    ),
  );
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        flex: 2,
        child: Text(
          label,
          style: const TextStyle(fontSize: 13, color: questMuted),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        flex: 3,
        child: Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: questBrown,
          ),
        ),
      ),
    ],
  );
}

enum _VoucherDestination { home, history }

class VoucherDetail extends StatefulWidget {
  const VoucherDetail({super.key, required this.api, required this.id});
  final QuestApi api;
  final String id;

  @override
  State<VoucherDetail> createState() => _VoucherDetailState();
}

class _VoucherDetailState extends State<VoucherDetail>
    with WidgetsBindingObserver {
  late Future<Json> _voucher = _load();

  Future<Json> _load() => widget.api.get('vouchers/${widget.id}');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _refresh() => setState(() {
    _voucher = _load();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: questCream,
    appBar: AppBar(
      backgroundColor: questCream,
      title: const Text('Voucher aktif'),
      actions: [
        IconButton(
          onPressed: _refresh,
          tooltip: 'Muat ulang status',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: RemoteContent(
      future: _voucher,
      retry: _refresh,
      builder: (voucher) {
        if (voucher['status'] == 'REDEEMED') {
          return _VoucherRedeemed(voucher: voucher);
        }
        if (voucher['status'] == 'EXPIRED') {
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            children: [
              if (voucher['isDemo'] == true)
                const Center(child: SimulationLabel()),
              const SizedBox(height: 8),
              QuestFeedback(
                art: 'empty-rewards',
                title: 'Voucher sudah kedaluwarsa',
                message:
                    'Berlaku sampai ${displayWita(voucher['expiresAt'] as String)}.',
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Lihat Reward Lain'),
              ),
            ],
          );
        }
        final token = voucher['token'] as String?;
        final expiresAt = displayWita(voucher['expiresAt'] as String);
        return Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  _refresh();
                  await _voucher.catchError((Object _) => <String, dynamic>{});
                },
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    // Dark brown success status pill matching Figma 21
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: questBrown,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.check_circle, color: questGold, size: 18),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Voucher berhasil diklaim',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Gold-bordered white QR ticket card matching Figma 21
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: questGold, width: 1.6),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x224A2B1A),
                            blurRadius: 10,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                      child: Column(
                        children: [
                          if (voucher['isDemo'] == true)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 4),
                              child: SimulationLabel(),
                            ),
                          Text(
                            voucher['title'] as String,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            voucher['merchantName'] as String,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              color: questMuted,
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (token != null) ...[
                            QrImageView(
                              data: token,
                              size: 196,
                              eyeStyle: const QrEyeStyle(
                                eyeShape: QrEyeShape.square,
                                color: questBrown,
                              ),
                              dataModuleStyle: const QrDataModuleStyle(
                                dataModuleShape: QrDataModuleShape.square,
                                color: questBrown,
                              ),
                            ),
                            const SizedBox(height: 12),
                            SelectableText(
                              token,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: questMaroon,
                                letterSpacing: 0.4,
                              ),
                            ),
                            const SizedBox(height: 4),
                            TextButton.icon(
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: token),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Kode voucher disalin'),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.copy, size: 16),
                              label: const Text('Salin kode'),
                            ),
                          ],
                          Text(
                            'Berlaku sampai $expiresAt',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              color: questMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Cara pakai card matching Figma 21
                    QuestCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cara pakai',
                            style: Theme.of(
                              context,
                            ).textTheme.titleSmall?.copyWith(fontSize: 14),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            voucher['isDemo'] == true
                                ? '1. Datang ke merchant simulasi sebelum masa berlaku habis.\n'
                                      '2. Tunjukkan QR atau kode voucher ke kasir.\n'
                                      '3. Satu voucher hanya bisa ditukar sekali.'
                                : '1. Datang ke merchant sebelum masa berlaku habis.\n'
                                      '2. Tunjukkan QR atau kode voucher ke kasir.\n'
                                      '3. Satu voucher hanya bisa ditukar sekali.',
                            style: const TextStyle(
                              fontSize: 13,
                              color: questMuted,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: FilledButton(
                onPressed: _refresh,
                child: const Text('Tunjukkan ke Kasir · Cek Status'),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _VoucherRedeemed extends StatelessWidget {
  const _VoucherRedeemed({required this.voucher});

  final Json voucher;

  @override
  Widget build(BuildContext context) {
    final redeemedAt = voucher['redeemedAt'] as String?;
    final theme = Theme.of(context);
    return ColoredBox(
      color: questSurface,
      child: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(8, 14, 8, 16),
                children: [
                  QuestReveal(
                    child: Column(
                      children: [
                        const QuestArt('voucher-celebration', height: 196),
                        const SizedBox(height: 10),
                        const QuestArt('voucher-used', height: 68),
                        const SizedBox(height: 14),
                        Text(
                          'Voucher berhasil dipakai!',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Terima kasih sudah mendukung usaha lokal Makassar.',
                          style: TextStyle(color: questMuted),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        QuestCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (voucher['isDemo'] == true)
                                const Padding(
                                  padding: EdgeInsets.only(bottom: 8),
                                  child: SimulationLabel(),
                                ),
                              _DetailRow(
                                'Merchant',
                                voucher['merchantName'] as String,
                              ),
                              const SizedBox(height: 8),
                              _DetailRow('Reward', voucher['title'] as String),
                              if (redeemedAt != null) ...[
                                const SizedBox(height: 8),
                                _DetailRow('Tanggal', displayWita(redeemedAt)),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, _VoucherDestination.home),
              child: const Text('Lanjut Jelajahi'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, _VoucherDestination.history),
              child: const Text('Lihat Riwayat'),
            ),
          ],
        ),
      ),
    );
  }
}

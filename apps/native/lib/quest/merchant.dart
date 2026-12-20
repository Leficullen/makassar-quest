import 'package:flutter/material.dart';

import 'api.dart';
import 'code_scan.dart';
import 'components.dart';
import 'vouchers.dart';

class MerchantScreen extends StatefulWidget {
  const MerchantScreen({
    super.key,
    required this.api,
    required this.displayName,
    required this.logout,
    this.authError,
    this.signingOut = false,
  });

  final QuestApi api;
  final String displayName;
  final VoidCallback logout;
  final String? authError;
  final bool signingOut;

  @override
  State<MerchantScreen> createState() => _MerchantScreenState();
}

class _MerchantScreenState extends State<MerchantScreen> {
  int _tab = 0; // 0 = Beranda, 1 = Riwayat
  int _historyFilter = 0; // 0 = Hari ini, 1 = 7 hari, 2 = Semua
  late Future<Json> _summary = _loadSummary();
  late Future<List<Json>> _history = _loadHistory();
  bool _validating = false;
  String? _error;

  Future<Json> _loadSummary() => widget.api.get('merchant/summary');

  Future<List<Json>> _loadHistory() =>
      widget.api.get('merchant/redemptions').then(jsonItems);

  void _refresh() => setState(() {
    _summary = _loadSummary();
    _history = _loadHistory();
  });

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'MQ';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  Future<void> _receiveCode({required bool scan}) async {
    if (_validating) return;
    final code = scan
        ? await Navigator.push<String>(
            context,
            MaterialPageRoute(
              builder: (_) => const CodeScanner(
                title: 'Scan QR Voucher',
                manualLabel: 'Kode voucher',
                isDemo: true,
              ),
            ),
          )
        : await enterCode(context, 'Kode voucher');
    if (!mounted || code == null) return;
    setState(() {
      _validating = true;
      _error = null;
    });
    try {
      final voucher = await widget.api.send(
        'POST',
        'merchant/vouchers/validate',
        body: {'token': code},
      );
      if (!mounted) return;
      final nextAction = await Navigator.push<String>(
        context,
        MaterialPageRoute<String>(
          builder: (_) =>
              _RedeemVoucher(api: widget.api, token: code, initial: voucher),
        ),
      );
      if (!mounted) return;
      _refresh();
      if (nextAction == 'scan') {
        setState(() => _validating = false);
        await _receiveCode(scan: true);
      }
    } on Exception catch (error) {
      if (!mounted) return;
      if (error is QuestFailure &&
          (error.statusCode == 404 ||
              error.statusCode == 409 ||
              error.statusCode == 410 ||
              error.statusCode == 403)) {
        final retry = await Navigator.of(context).push<String>(
          MaterialPageRoute(
            builder: (_) => _VerificationErrorScreen(message: error.message),
          ),
        );
        if (retry != null && mounted) {
          setState(() => _validating = false);
          await _receiveCode(scan: retry == 'scan');
        }
      } else {
        setState(() => _error = failureText(error));
      }
    } finally {
      if (mounted) setState(() => _validating = false);
    }
  }

  List<Json> _filterHistory(List<Json> rows) {
    if (_historyFilter == 2) return rows;
    final nowWita = DateTime.now().toUtc().add(const Duration(hours: 8));
    final startOfTodayWita = DateTime.utc(
      nowWita.year,
      nowWita.month,
      nowWita.day,
    );
    final cutoff = _historyFilter == 0
        ? startOfTodayWita
        : startOfTodayWita.subtract(const Duration(days: 6));
    return rows.where((row) {
      final raw = row['redeemedAt'] as String?;
      if (raw == null) return false;
      final dt = DateTime.tryParse(raw)?.toUtc().add(const Duration(hours: 8));
      return dt != null && !dt.isBefore(cutoff);
    }).toList();
  }

  Widget _buildHomeTab() => RefreshIndicator(
    onRefresh: () async {
      _refresh();
      await _summary.catchError((Object _) => <String, dynamic>{});
    },
    child: RemoteContent(
      future: _summary,
      retry: _refresh,
      builder: (data) {
        final merchantName = data['merchantName'] as String? ?? widget.displayName;
        final todayCount = data['todayRedeemedCount'] as int? ?? 0;
        final recent = jsonItems(data, 'recentRedemptions');

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            // Header matching Figma M2 Beranda Merchant
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: questMaroon,
                    shape: BoxShape.circle,
                    border: Border.all(color: questGold, width: 2.5),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _initials(merchantName),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Selamat bertugas,',
                        style: TextStyle(fontSize: 12, color: questMuted),
                      ),
                      Text(
                        merchantName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE3F6EB),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'Merchant terverifikasi',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1B7A46),
                              ),
                            ),
                          ),
                          const SimulationLabel(),
                        ],
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: widget.signingOut ? null : widget.logout,
                  style: TextButton.styleFrom(
                    foregroundColor: questMaroon,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('Keluar'),
                ),
              ],
            ),
            if (widget.authError != null) ...[
              const SizedBox(height: 8),
              Text(
                widget.authError!,
                style: const TextStyle(color: questMaroon, fontSize: 13),
              ),
            ],
            const SizedBox(height: 16),
            // Daily redemption stats card with 7-day strip (Figma M2)
            _MerchantStatsCard(todayCount: todayCount),
            const SizedBox(height: 16),
            // Maroon Scan QR Voucher CTA card (Figma M2)
            Container(
              decoration: BoxDecoration(
                color: questMaroon,
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x285A1414),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(18, 18, 14, 18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Scan QR Voucher',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Arahkan kamera ke QR milik wisatawan, lalu konfirmasi penukarannya.',
                          style: TextStyle(
                            color: Color(0xFFF6E6E6),
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: questGold,
                            foregroundColor: questBrown,
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 10,
                            ),
                            textStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: _validating
                              ? null
                              : () => _receiveCode(scan: true),
                          child: const Text('Mulai Scan'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const QuestArt('qoqo-merchant', width: 96, height: 112),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton.icon(
                onPressed: _validating
                    ? null
                    : () => _receiveCode(scan: false),
                icon: const Icon(Icons.keyboard_alt_outlined, size: 18),
                label: const Text('Input kode manual'),
              ),
            ),
            if (_validating) const LinearProgressIndicator(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _error!,
                  style: const TextStyle(color: questMaroon, fontSize: 13),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Penukaran terakhir',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _tab = 1),
                  child: const Text('Lihat semua'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (recent.isEmpty)
              const QuestCard(
                child: Text(
                  'Belum ada penukaran voucher.',
                  style: TextStyle(color: questMuted),
                ),
              )
            else
              for (final row in recent)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RedemptionRowCard(row: row),
                ),
          ],
        );
      },
    ),
  );

  Widget _buildHistoryTab() => RefreshIndicator(
    onRefresh: () async {
      _refresh();
      await _history.catchError((Object _) => <Json>[]);
    },
    child: RemoteContent(
      future: _history,
      retry: _refresh,
      builder: (rows) {
        final filtered = _filterHistory(rows);
        final periodLabel = _historyFilter == 0
            ? 'hari ini'
            : _historyFilter == 1
            ? 'dalam 7 hari terakhir'
            : 'total';

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Riwayat penukaran',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                const SimulationLabel(),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final (id, label) in [
                  (0, 'Hari ini'),
                  (1, '7 hari'),
                  (2, 'Semua'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => setState(() => _historyFilter = id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _historyFilter == id
                              ? questMaroon
                              : Colors.white,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: _historyFilter == id
                                ? questMaroon
                                : questBorder,
                          ),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _historyFilter == id
                                ? Colors.white
                                : questBrown,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFE3F6EB),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${filtered.length} voucher ditukar $periodLabel',
                style: const TextStyle(
                  color: Color(0xFF1B7A46),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (filtered.isEmpty)
              const QuestCard(
                child: Text(
                  'Belum ada penukaran pada periode ini.',
                  style: TextStyle(color: questMuted),
                ),
              )
            else
              for (final row in filtered)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RedemptionRowCard(row: row),
                ),
          ],
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: questSurface,
    body: SafeArea(
      bottom: false,
      child: _tab == 0 ? _buildHomeTab() : _buildHistoryTab(),
    ),
    bottomNavigationBar: _MerchantBottomBar(
      activeTab: _tab,
      onSelectTab: (index) => setState(() => _tab = index),
      onScan: () => _receiveCode(scan: true),
    ),
  );
}

class _MerchantStatsCard extends StatelessWidget {
  const _MerchantStatsCard({required this.todayCount});

  final int todayCount;

  @override
  Widget build(BuildContext context) {
    final nowWita = DateTime.now().toUtc().add(const Duration(hours: 8));
    // DateTime.weekday: Mon=1..Sun=7 -> map to index 0=Min, 1=Sen..6=Sab
    final todayIndex = nowWita.weekday % 7;
    const dayLabels = ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];
    const barHeights = [14.0, 18.0, 12.0, 22.0, 16.0, 20.0, 26.0];

    return QuestCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '$todayCount',
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  color: questMaroon,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE3F6EB),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  todayCount > 0 ? '+$todayCount hari ini' : 'Aktif hari ini',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1B7A46),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'voucher ditukar hari ini',
            style: TextStyle(fontSize: 13, color: questMuted),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < dayLabels.length; i++)
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 22,
                        height: i == todayIndex
                            ? (todayCount > 0 ? 30.0 : 22.0)
                            : barHeights[i],
                        decoration: BoxDecoration(
                          color: i == todayIndex
                              ? questGold
                              : const Color(0xFFEDE2D1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        dayLabels[i],
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: i == todayIndex
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: i == todayIndex ? questBrown : questMuted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RedemptionRowCard extends StatelessWidget {
  const _RedemptionRowCard({required this.row});

  final Json row;

  @override
  Widget build(BuildContext context) {
    final voucherId = row['voucherId'] as String? ?? '';
    final shortId = voucherId.length >= 6
        ? 'MQ-${voucherId.substring(0, 6).toUpperCase()}'
        : voucherId.toUpperCase();
    final timeText = displayWita(row['redeemedAt'] as String);

    return QuestCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row['title'] as String,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 3),
                Text(
                  shortId.isNotEmpty ? '$shortId · $timeText' : timeText,
                  style: const TextStyle(fontSize: 12, color: questMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFE3F6EB),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'Berhasil',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1B7A46),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MerchantBottomBar extends StatelessWidget {
  const _MerchantBottomBar({
    required this.activeTab,
    required this.onSelectTab,
    required this.onScan,
  });

  final int activeTab;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: questBorder)),
    ),
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: 68,
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => onSelectTab(0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      activeTab == 0
                          ? Icons.storefront
                          : Icons.storefront_outlined,
                      color: activeTab == 0 ? questMaroon : questMuted,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Beranda',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: activeTab == 0
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: activeTab == 0 ? questMaroon : questMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: InkWell(
                onTap: onScan,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: questMaroon,
                        shape: BoxShape.circle,
                        border: Border.all(color: questGold, width: 3),
                      ),
                      child: const Icon(
                        Icons.qr_code_scanner,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Scan',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: questBrown,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: InkWell(
                onTap: () => onSelectTab(1),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.history,
                      color: activeTab == 1 ? questMaroon : questMuted,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Riwayat',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: activeTab == 1
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: activeTab == 1 ? questMaroon : questMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _VerificationErrorScreen extends StatelessWidget {
  const _VerificationErrorScreen({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: questSurface,
    appBar: AppBar(title: const Text('Hasil Verifikasi')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      children: [
        const Center(child: QuestArt('voucher-error', height: 156)),
        const SizedBox(height: 16),
        Text(
          'Voucher tidak bisa ditukar',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: questMuted, height: 1.45),
        ),
        const SizedBox(height: 20),
        QuestCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Voucher juga ditolak jika:',
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontSize: 13.5),
              ),
              const SizedBox(height: 10),
              const Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ReasonPill(
                    label: 'Sudah dipakai',
                    bg: Color(0xFFFDE8E8),
                    fg: questMaroon,
                  ),
                  _ReasonPill(
                    label: 'Kedaluwarsa',
                    bg: Color(0xFFFEF3D6),
                    fg: Color(0xFF9A6700),
                  ),
                  _ReasonPill(
                    label: 'Bukan untuk toko ini',
                    bg: questBlue,
                    fg: Color(0xFF1F5A8C),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: () => Navigator.pop(context, 'scan'),
            child: const Text('Scan Ulang'),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.pop(context, 'manual'),
            child: const Text('Input Kode Manual'),
          ),
        ],
      ),
    ),
  );
}

class _ReasonPill extends StatelessWidget {
  const _ReasonPill({required this.label, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
    ),
  );
}

class _RedeemVoucher extends StatefulWidget {
  const _RedeemVoucher({
    required this.api,
    required this.token,
    required this.initial,
  });
  final QuestApi api;
  final String token;
  final Json initial;

  @override
  State<_RedeemVoucher> createState() => _RedeemVoucherState();
}

class _RedeemVoucherState extends State<_RedeemVoucher> {
  final _retryKey = newRequestKey();
  Json? _result;
  String? _error;
  bool _busy = false;

  Future<void> _redeem() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = await widget.api.send(
        'POST',
        'merchant/vouchers/redeem',
        body: {'token': widget.token},
        retryKey: _retryKey,
      );
      if (mounted) setState(() => _result = data);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = failureText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final title = widget.initial['title'] as String;
    final merchantName = widget.initial['merchantName'] as String;

    // M5 Penukaran Berhasil
    if (result != null) {
      return Scaffold(
        backgroundColor: questSurface,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 36, 24, 24),
            children: [
              QuestReveal(
                child: Column(
                  children: [
                    const QuestArt('redeem-qoqo', height: 170),
                    const SizedBox(height: 16),
                    Text(
                      'Penukaran berhasil!',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Voucher $title sudah ditandai terpakai. Berikan potongan ke wisatawan.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: questMuted, height: 1.45),
                    ),
                    const SizedBox(height: 20),
                    QuestCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.initial['isDemo'] == true)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 8),
                              child: SimulationLabel(),
                            ),
                          _MerchantKeyValue('Kode', widget.token),
                          const SizedBox(height: 8),
                          _MerchantKeyValue(
                            'Waktu',
                            displayWita(result['redeemedAt'] as String),
                          ),
                          const SizedBox(height: 8),
                          _MerchantKeyValue('Ditukar di', merchantName),
                          const SizedBox(height: 8),
                          const _MerchantKeyValue(
                            'Status',
                            'Terpakai',
                            valueColor: Color(0xFF1B7A46),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                onPressed: () => Navigator.pop(context, 'scan'),
                child: const Text('Scan Voucher Lain'),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Kembali ke Beranda'),
              ),
            ],
          ),
        ),
      );
    }

    // M4 Voucher Valid
    final art = rewardArtFor(title, merchantName);
    final expiresAt = displayWita(widget.initial['expiresAt'] as String);
    return Scaffold(
      backgroundColor: questSurface,
      appBar: AppBar(title: const Text('Verifikasi Voucher')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFE3F6EB),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              children: [
                Icon(Icons.check_circle, color: Color(0xFF1B7A46), size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Voucher valid dan belum dipakai',
                    style: TextStyle(
                      color: Color(0xFF1B7A46),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          QuestCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: questSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: questBorder),
                      ),
                      alignment: Alignment.center,
                      child: QuestArt(art, width: 42, height: 42),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.initial['isDemo'] == true)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 2),
                              child: SimulationLabel(),
                            ),
                          Text(
                            title,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            merchantName,
                            style: const TextStyle(
                              fontSize: 13,
                              color: questMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Divider(height: 1, color: questBorder),
                ),
                _MerchantKeyValue(
                  'Kode',
                  widget.token,
                  valueColor: questMaroon,
                ),
                const SizedBox(height: 8),
                _MerchantKeyValue('Merchant', merchantName),
                const SizedBox(height: 8),
                _MerchantKeyValue('Berlaku s.d.', expiresAt),
              ],
            ),
          ),
          const SizedBox(height: 14),
          QuestCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pemeriksaan sistem',
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 10),
                for (final item in const [
                  'Kode terdaftar di sistem',
                  'Belum pernah dipakai',
                  'Masih dalam masa berlaku',
                  'Berlaku untuk toko ini',
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_circle,
                          size: 18,
                          color: questGold,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item,
                            style: const TextStyle(
                              fontSize: 13,
                              color: questBrown,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3D6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFF3D999)),
            ),
            child: const Text(
              'Sekali dikonfirmasi, voucher langsung terpakai dan tidak bisa dipakai lagi.',
              style: TextStyle(
                fontSize: 12.5,
                color: Color(0xFF7A5200),
                height: 1.4,
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(color: questMaroon, fontSize: 13),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: _busy ? null : _redeem,
              child: Text(_busy ? 'Memproses…' : 'Konfirmasi Penukaran'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: _busy ? null : () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MerchantKeyValue extends StatelessWidget {
  const _MerchantKeyValue(this.label, this.value, {this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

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
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: valueColor ?? questBrown,
          ),
        ),
      ),
    ],
  );
}

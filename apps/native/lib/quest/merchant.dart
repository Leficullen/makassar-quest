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
  late Future<Json> _summary = _load();
  bool _validating = false;
  String? _error;

  Future<Json> _load() => widget.api.get('merchant/summary');

  void _refresh() => setState(() {
    _summary = _load();
  });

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
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              _RedeemVoucher(api: widget.api, token: code, initial: voucher),
        ),
      );
      if (mounted) _refresh();
    } on Exception catch (error) {
      if (!mounted) return;
      if (error is QuestFailure &&
          (error.statusCode == 404 ||
              error.statusCode == 409 ||
              error.statusCode == 410 ||
              error.statusCode == 403)) {
        final retry = await Navigator.of(context).push<String>(
          MaterialPageRoute(
            builder: (context) => Scaffold(
              appBar: AppBar(title: const Text('Hasil Verifikasi')),
              body: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const SimulationLabel(),
                  QuestFeedback(
                    art: 'voucher-error',
                    title: 'Voucher tidak bisa ditukar',
                    message: error.message,
                  ),
                ],
              ),
              bottomNavigationBar: SafeArea(
                minimum: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      onPressed: () => Navigator.pop(context, 'scan'),
                      child: const Text('Scan Ulang'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, 'manual'),
                      child: const Text('Input Kode Manual'),
                    ),
                  ],
                ),
              ),
            ),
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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Akun merchant'),
      actions: [
        TextButton(
          onPressed: widget.signingOut ? null : widget.logout,
          child: const Text('Keluar'),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const SimulationLabel(),
        const Text('Voucher simulasi tidak berlaku di bisnis nyata.'),
        Text(widget.displayName, style: Theme.of(context).textTheme.titleLarge),
        if (widget.authError != null)
          Text(widget.authError!, style: const TextStyle(color: questMaroon)),
        const SizedBox(height: 12),
        RemoteContent(
          future: _summary,
          retry: _refresh,
          builder: (data) => QuestCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data['merchantName'] as String,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  '${data['todayRedeemedCount']}',
                  style: Theme.of(
                    context,
                  ).textTheme.headlineLarge?.copyWith(color: questMaroon),
                ),
                const Text('voucher ditukar hari ini'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: questMaroon,
            borderRadius: BorderRadius.circular(24),
          ),
          padding: const EdgeInsets.all(18),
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
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Pindai kode wisatawan, lalu konfirmasi penukarannya.',
                      style: TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: questGold,
                        foregroundColor: questBrown,
                      ),
                      onPressed: _validating
                          ? null
                          : () => _receiveCode(scan: true),
                      child: const Text('Mulai scan'),
                    ),
                  ],
                ),
              ),
              const QuestArt('qoqo-merchant', width: 94, height: 116),
            ],
          ),
        ),
        TextButton(
          onPressed: _validating ? null : () => _receiveCode(scan: false),
          child: const Text('Input kode manual'),
        ),
        if (_validating) const LinearProgressIndicator(),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: questMaroon)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                'Penukaran terakhir',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => _MerchantHistory(api: widget.api),
                ),
              ),
              child: const Text('Lihat semua'),
            ),
          ],
        ),
        RemoteContent(
          future: _summary,
          retry: _refresh,
          builder: (data) =>
              _HistoryRows(rows: jsonItems(data, 'recentRedemptions')),
        ),
      ],
    ),
  );
}

class _HistoryRows extends StatelessWidget {
  const _HistoryRows({required this.rows});
  final List<Json> rows;

  @override
  Widget build(BuildContext context) => QuestCard(
    child: rows.isEmpty
        ? const Text('Belum ada penukaran.')
        : Column(
            children: [
              for (final row in rows)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(row['title'] as String),
                  subtitle: Text(displayWita(row['redeemedAt'] as String)),
                  trailing: const Icon(
                    Icons.check_circle_outline,
                    color: Colors.green,
                    semanticLabel: 'Berhasil',
                  ),
                ),
            ],
          ),
  );
}

class _MerchantHistory extends StatefulWidget {
  const _MerchantHistory({required this.api});
  final QuestApi api;

  @override
  State<_MerchantHistory> createState() => _MerchantHistoryState();
}

class _MerchantHistoryState extends State<_MerchantHistory> {
  late Future<List<Json>> _history = _load();
  Future<List<Json>> _load() =>
      widget.api.get('merchant/redemptions').then(jsonItems);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Riwayat penukaran')),
    body: RemoteContent(
      future: _history,
      retry: () => setState(() {
        _history = _load();
      }),
      builder: (rows) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SimulationLabel(),
          _HistoryRows(rows: rows),
        ],
      ),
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
    if (result != null) {
      return Scaffold(
        appBar: AppBar(),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SimulationLabel(),
            QuestFeedback(
              art: 'redeem-qoqo',
              title: 'Penukaran berhasil',
              message:
                  'Voucher ${widget.initial['title']} sudah ditandai terpakai.',
              details: QuestCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Waktu  ${displayWita(result['redeemedAt'] as String)}',
                    ),
                    Text('Ditukar di  ${widget.initial['merchantName']}'),
                    const Text('Status  Terpakai'),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kembali ke merchant'),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Verifikasi voucher')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SimulationLabel(),
          const SizedBox(height: 12),
          QuestCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.initial['title'] as String,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(widget.initial['merchantName'] as String),
                const SizedBox(height: 12),
                const Text('Voucher valid dan belum dipakai'),
                Text(
                  'Berlaku sampai ${displayWita(widget.initial['expiresAt'] as String)}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: questMaroon)),
          const Text('Setelah dikonfirmasi, voucher tidak dapat dipakai lagi.'),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _redeem,
            child: Text(_busy ? 'Memproses…' : 'Konfirmasi penukaran'),
          ),
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
        ],
      ),
    );
  }
}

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
  'REDEEMED': 'Ditukar',
  'EXPIRED': 'Kedaluwarsa',
};

const rewardReasons = {
  'NOT_LOGGED_IN': 'Masuk untuk melihat kelayakan voucher.',
  'VISIT_REQUIRED': 'Selesaikan check-in pengalaman yang disyaratkan.',
  'NOT_STARTED': 'Kampanye belum mulai.',
  'QUOTA_EXHAUSTED': 'Kuota habis.',
  'INACTIVE': 'Kampanye tidak aktif.',
};

class RewardsScreen extends StatefulWidget {
  const RewardsScreen({
    super.key,
    required this.api,
    required this.tourist,
    required this.requireLogin,
  });
  final QuestApi api;
  final bool tourist;
  final VoidCallback requireLogin;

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

  Future<void> _open(Json row) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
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
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            for (final (id, label) in [
              (0, 'Explore'),
              (1, 'Voucher saya'),
              (2, 'Riwayat'),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  selected: _section == id,
                  label: Text(label),
                  onSelected: (_) {
                    if (id != 0 && !widget.tourist) {
                      return widget.requireLogin();
                    }
                    _section = id;
                    _reload();
                  },
                ),
              ),
          ],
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
            return RefreshIndicator(
              onRefresh: () async {
                _reload();
                await _items.catchError((Object _) => <Json>[]);
              },
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: items.isEmpty ? 1 : items.length,
                itemBuilder: (_, index) {
                  if (items.isEmpty) {
                    return QuestFeedback(
                      art: 'empty-rewards',
                      title: _section == 0
                          ? 'Belum ada reward'
                          : 'Belum ada voucher',
                      message: _section == 0
                          ? 'Reward muncul saat ada merchant yang berpartisipasi.'
                          : 'Voucher akan muncul setelah kamu melakukan klaim.',
                    );
                  }
                  final item = items[index];
                  return _RewardCard(
                    data: item,
                    action: _section == 0 ? 'Lihat syarat' : 'Lihat voucher',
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

class _RewardCard extends StatelessWidget {
  const _RewardCard({required this.data, this.onTap, this.action});
  final Json data;
  final VoidCallback? onTap;
  final String? action;

  @override
  Widget build(BuildContext context) => QuestCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if ((data['title'] as String).contains('Pisang Ijo'))
              const QuestArt('pisang-reward', width: 64, height: 64)
            else
              const QuestArt('rewards', width: 56, height: 56),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (data['isDemo'] == true) const SimulationLabel(),
                  Text(
                    data['title'] as String,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(data['merchantName'] as String),
                  Text(
                    rewardStatus[data['status']] ?? '',
                    style: const TextStyle(color: questMaroon),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (onTap != null)
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton(onPressed: onTap, child: Text(action!)),
          ),
      ],
    ),
  );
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
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => VoucherDetail(api: widget.api, id: id),
      ),
    );
    if (mounted) _refresh();
  }

  Future<void> _claim(Json data) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Klaim voucher simulasi?'),
        content: Text(data['title'] as String),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Klaim'),
          ),
        ],
      ),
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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detail reward')),
    body: RemoteContent(
      future: _data,
      retry: _refresh,
      builder: (result) {
        final (data, experiences) = result;
        final required = (data['requiredExperienceIds'] as List).cast<String>();
        final missing = (data['missingExperienceIds'] as List).cast<String>();
        final experienceNames = {
          for (final row in experiences)
            row['id'] as String: row['name'] as String,
        };
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _RewardCard(data: data),
            const SizedBox(height: 14),
            QuestCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Potongan ${data['discountPercent']}% · min. ${rupiah(data['minSpendIdr'] as int)}',
                  ),
                  Text(
                    'Kuota ${data['quotaRemaining']} / ${data['quotaTotal']}',
                  ),
                  Text('Berakhir ${displayWita(data['endsAt'] as String)}'),
                  const SizedBox(height: 12),
                  const Text('Syarat kunjungan'),
                  for (final id in required)
                    Text(
                      '${missing.contains(id) ? '○' : '✓'} ${experienceNames[id] ?? 'Pengalaman katalog'}',
                    ),
                  for (final reason in (data['lockedReasons'] as List))
                    Text(rewardReasons[reason] ?? ''),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (data['voucherId'] != null)
              FilledButton(
                onPressed: () => _showVoucher(data['voucherId'] as String),
                child: const Text('Lihat voucher'),
              )
            else if (!widget.tourist)
              FilledButton(
                onPressed: widget.requireLogin,
                child: const Text('Masuk'),
              )
            else if (data['status'] == 'ELIGIBLE')
              FilledButton(
                onPressed: _claiming ? null : () => _claim(data),
                child: Text(_claiming ? 'Mengklaim…' : 'Klaim voucher'),
              ),
          ],
        );
      },
    ),
  );
}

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
      title: const Text('Voucher'),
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
        if (voucher['status'] == 'EXPIRED') {
          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            children: [
              const SimulationLabel(),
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
        return RefreshIndicator(
          onRefresh: () async {
            _refresh();
            await _voucher.catchError((Object _) => <String, dynamic>{});
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              _RewardCard(data: voucher),
              const SizedBox(height: 16),
              QuestCard(
                child: Column(
                  children: [
                    if (token != null) ...[
                      QrImageView(data: token, size: 195),
                      SelectableText(token, textAlign: TextAlign.center),
                      TextButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: token));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Kode disalin')),
                            );
                          }
                        },
                        icon: const Icon(Icons.copy),
                        label: const Text('Salin kode'),
                      ),
                    ],
                    Text(
                      'Berlaku sampai ${displayWita(voucher['expiresAt'] as String)}',
                    ),
                    if (voucher['redeemedAt'] != null)
                      Text(
                        'Ditukar ${displayWita(voucher['redeemedAt'] as String)}',
                      ),
                  ],
                ),
              ),
              if (token != null)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Tunjukkan QR atau kode ke merchant demo. Voucher simulasi hanya bisa ditukar sekali.',
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

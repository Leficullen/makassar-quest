import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geolocator/geolocator.dart';

import 'api.dart';
import 'catalog.dart';
import 'catalog_images.dart';
import 'components.dart';

const emptyPreferences = <String, dynamic>{
  'interests': <String>[],
  'durationMinutes': null,
  'budgetMaxIdr': null,
  'area': null,
  'travelerType': null,
  'partyType': null,
  'travelStyle': null,
};

Future<Json> readDiscoveryLocation() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const QuestFailure(
      'Lokasi perangkat mati. Kamu tetap bisa memilih area dari preferensi.',
      code: 'LOCATION_SERVICE_DISABLED',
    );
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission != LocationPermission.always &&
      permission != LocationPermission.whileInUse) {
    throw const QuestFailure(
      'Izin lokasi tidak tersedia. Coba pilih area dari preferensi.',
      code: 'LOCATION_PERMISSION_DENIED',
    );
  }
  final position = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.low,
      timeLimit: Duration(seconds: 8),
    ),
  );
  return {
    'latitude': (position.latitude * 1000).round() / 1000,
    'longitude': (position.longitude * 1000).round() / 1000,
  };
}

const _qoqoQuickPrompts = [
  'Kuliner khas di dekatku',
  'Aku punya waktu 2 jam',
  'Oleh-oleh khas Makassar',
  'Wisata sejarah & budaya',
];

class DiscoveryScreen extends StatefulWidget {
  const DiscoveryScreen({
    super.key,
    required this.api,
    required this.onOpen,
    required this.onExplore,
    required this.onPreferences,
    this.next = false,
    this.ask = false,
    this.guestPreferences,
    this.initialLocation,
    this.initialPrompt,
  });

  final QuestApi api;
  final void Function(Experience, String) onOpen;
  final ValueChanged<String?> onExplore;
  final VoidCallback onPreferences;
  final bool next;
  final bool ask;
  final Json? guestPreferences;
  final Json? initialLocation;
  final String? initialPrompt;

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _QoqoTurn {
  _QoqoTurn({required this.id, required this.prompt});

  final int id;
  final String prompt;
  Json? data;
  String? error;
  bool loading = true;
  int altOffset = 0;
  bool typed = false;
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  final _prompt = TextEditingController();
  final _chatScroll = ScrollController();
  final List<_QoqoTurn> _turns = [];
  int _turnSeq = 0;
  late String? _submitted = widget.initialPrompt?.trim().isNotEmpty == true
      ? widget.initialPrompt!.trim()
      : null;
  late Json? _location = widget.initialLocation;
  bool _locating = false;
  int _selectedNext = 0;
  late Future<Json> _data = _load();

  @override
  void initState() {
    super.initState();
    if (widget.ask && _submitted != null) {
      final firstPrompt = _submitted!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sendChatTurn(firstPrompt);
      });
    }
  }

  Future<Json> _load([String? promptOverride]) => widget.api.send(
    'POST',
    widget.next ? 'discovery/next' : 'discovery',
    body: {
      if (widget.guestPreferences != null)
        'preferences': widget.guestPreferences,
      if ((promptOverride ?? _submitted) != null)
        'prompt': promptOverride ?? _submitted,
      if (_location != null) 'location': _location,
    },
  );

  @override
  void didUpdateWidget(covariant DiscoveryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.guestPreferences != widget.guestPreferences) _data = _load();
  }

  @override
  void dispose() {
    _prompt.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_chatScroll.hasClients) return;
      _chatScroll.animateTo(
        _chatScroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _refresh() => setState(() {
    _selectedNext = 0;
    _data = _load();
  });

  Future<void> _sendChatTurn(String text) async {
    final turn = _QoqoTurn(id: ++_turnSeq, prompt: text);
    setState(() {
      _submitted = text;
      _turns.add(turn);
    });
    _scrollToBottom();
    try {
      final result = await _load(text);
      if (!mounted) return;
      setState(() {
        turn.data = result;
        turn.loading = false;
      });
      _scrollToBottom();
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        turn.error = failureText(error);
        turn.loading = false;
        turn.typed = true;
      });
      _scrollToBottom();
    }
  }

  Future<void> _retryTurn(_QoqoTurn turn) async {
    setState(() {
      turn.loading = true;
      turn.error = null;
      turn.data = null;
      turn.typed = false;
      turn.altOffset = 0;
    });
    _scrollToBottom();
    try {
      final result = await _load(turn.prompt);
      if (!mounted) return;
      setState(() {
        turn.data = result;
        turn.loading = false;
      });
      _scrollToBottom();
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        turn.error = failureText(error);
        turn.loading = false;
        turn.typed = true;
      });
      _scrollToBottom();
    }
  }

  void _submit([String? preset]) {
    FocusScope.of(context).unfocus();
    final text = (preset ?? _prompt.text).trim();
    if (text.isEmpty) return;
    if (widget.ask && _turns.any((t) => t.loading)) return;
    _prompt.clear();
    if (widget.ask) {
      _sendChatTurn(text);
    } else {
      setState(() {
        _submitted = text;
        _data = _load();
      });
    }
  }

  Future<void> _useLocation() async {
    setState(() => _locating = true);
    try {
      final location = await readDiscoveryLocation();
      if (!mounted) return;
      _location = location;
      _refresh();
    } on Exception catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _openAsk([String? initialPrompt]) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Ask Qoqo')),
          body: DiscoveryScreen(
            api: widget.api,
            ask: true,
            guestPreferences: widget.guestPreferences,
            initialLocation: _location,
            initialPrompt: initialPrompt,
            onOpen: widget.onOpen,
            onExplore: widget.onExplore,
            onPreferences: widget.onPreferences,
          ),
        ),
      ),
    );
  }

  Widget _categoryIcon(String code) => switch (code) {
    'CULINARY' => const QuestArt('map-category-food', width: 18, height: 18),
    'HERITAGE' || 'CULTURE' => const QuestArt(
      'map-category-culture',
      width: 18,
      height: 18,
    ),
    'CRAFT' || 'SOUVENIR' => const QuestArt(
      'map-category-craft',
      width: 18,
      height: 18,
    ),
    'HIDDEN_GEM' => const QuestArt(
      'map-category-hidden',
      width: 18,
      height: 18,
    ),
    _ => const Icon(Icons.explore_outlined, size: 17, color: questMaroon),
  };

  Widget _quickPromptChip(String text, VoidCallback onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(999),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: questBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.auto_awesome, size: 13, color: questMaroon),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: questBrown,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _hero(Json row) {
    final item = Experience(row['experience'] as Json);
    final meta = <String>[
      categoryLabels[item.category] ?? item.category,
      if (row['distanceKm'] != null) '±${row['distanceKm']} km',
      if (item.price != 'Belum diketahui') item.price,
      if (item.duration != null) item.durationText,
    ];
    return QuestCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
            child: item.isCoto
                ? const ColoredBox(
                    color: Color(0xfffbe5ab),
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: QuestArt('coto-card', height: 120),
                    ),
                  )
                : SizedBox(
                    height: 156,
                    width: double.infinity,
                    child: CatalogImages(
                      id: item.id,
                      compact: true,
                      fallback: ExperienceHeroIllustration(
                        category: item.category,
                        height: 156,
                      ),
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (item.isDemo)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: SimulationLabel(),
                  )
                else
                  const Text(
                    'Rekomendasi untukmu hari ini',
                    style: TextStyle(
                      color: questMaroon,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                const SizedBox(height: 2),
                Text(
                  item.name,
                  style: Theme.of(
                    context,
                  ).textTheme.headlineSmall?.copyWith(color: questBrown),
                ),
                const SizedBox(height: 4),
                Text(
                  meta.join(' · '),
                  style: const TextStyle(
                    color: questMuted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (item.provenance?['coordinatePrecision'] ==
                    'island_centroid') ...[
                  const SizedBox(height: 4),
                  const Text(
                    'Perjalanan memerlukan penyeberangan.',
                    style: TextStyle(color: questMuted, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  row['reason'] as String,
                  style: const TextStyle(
                    color: questBrown,
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => widget.onOpen(item, row['reason'] as String),
                  child: const Text('Jelajahi Sekarang'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAskScreen(BuildContext context) {
    final busy = _turns.any((turn) => turn.loading);
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _chatScroll,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const QuestArt('qoqo', width: 54, height: 62),
                  const SizedBox(width: 10),
                  Expanded(
                    child: QuestCard(
                      padding: const EdgeInsets.all(14),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Qoqo',
                            style: TextStyle(
                              color: questMaroon,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Hai! Lagi cari kuliner, oleh-oleh, atau wisata sejarah di Makassar? Ceritain aja waktumu atau keinginanmu di bawah, ya.',
                            style: TextStyle(
                              color: questBrown,
                              fontSize: 13.5,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              for (final turn in _turns) ...[
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 280),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: const BoxDecoration(
                      color: questMaroon,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(18),
                        topRight: Radius.circular(18),
                        bottomLeft: Radius.circular(18),
                        bottomRight: Radius.circular(6),
                      ),
                    ),
                    child: Text(
                      turn.prompt,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (turn.loading)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const QuestArt('loading-qoqo', width: 52, height: 60),
                      const SizedBox(width: 10),
                      Expanded(
                        child: QuestCard(
                          padding: const EdgeInsets.all(14),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Qoqo',
                                style: TextStyle(
                                  color: questMaroon,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 6),
                              _TypingIndicator(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                else if (turn.error != null)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const QuestArt('qoqo', width: 52, height: 60),
                      const SizedBox(width: 10),
                      Expanded(
                        child: QuestCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                turn.error!,
                                style: const TextStyle(
                                  color: questBrown,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextButton(
                                onPressed: () => _retryTurn(turn),
                                child: const Text('Coba lagi'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  _buildAskTurnResult(context, turn),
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
            minimum: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < _qoqoQuickPrompts.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        _quickPromptChip(
                          _qoqoQuickPrompts[i],
                          busy ? () {} : () => _submit(_qoqoQuickPrompts[i]),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _prompt,
                        enabled: !busy,
                        maxLength: 500,
                        onSubmitted: (_) => _submit(),
                        textInputAction: TextInputAction.send,
                        decoration: const InputDecoration(
                          hintText: 'Tulis pertanyaanmu...',
                          hintStyle: TextStyle(color: questMuted, fontSize: 14),
                          counterText: '',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          prefixIcon: Icon(
                            Icons.auto_awesome,
                            size: 18,
                            color: questMaroon,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Material(
                      color: busy
                          ? questMaroon.withValues(alpha: 0.45)
                          : questMaroon,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: IconButton(
                        onPressed: busy ? null : _submit,
                        tooltip: 'Kirim pertanyaan',
                        icon: busy
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.send_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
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
  }

  Widget _buildAskTurnResult(BuildContext context, _QoqoTurn turn) {
    final data = turn.data!;
    final allRows = jsonItems(data);
    final rows = allRows.isEmpty
        ? allRows
        : [
            ...allRows.skip(turn.altOffset % allRows.length),
            ...allRows.take(turn.altOffset % allRows.length),
          ];
    final rawReply = (data['reply'] as String?)?.trim();
    final topExp = rows.isNotEmpty
        ? Experience(rows.first['experience'] as Json)
        : null;
    final topReason = rows.isNotEmpty
        ? (rows.first['reason'] as String?)?.trim()
        : null;
    final qoqoReply =
        (turn.altOffset == 0 && rawReply != null && rawReply.isNotEmpty)
        ? rawReply
        : topExp != null
        ? 'Aku pilihkan ${topExp.name}${topExp.area != null ? ' di ${topExp.area}' : ''} karena ${topReason?.toLowerCase() ?? 'cocok dengan pilihanmu'}. ${topExp.description}'
        : 'Aku belum nemu tempat yang pas dengan permintaan itu. Coba ubah kata kuncinya, ya!';
    final primary = rows.take(2).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data['fallbackReason'] != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: questCream.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: questBorder),
            ),
            child: const Text(
              'Qoqo sedang tidak tersedia. Rekomendasi memakai aturan katalog.',
              style: TextStyle(color: questMuted, fontSize: 12.5),
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const QuestArt('qoqo', width: 52, height: 60),
            const SizedBox(width: 10),
            Expanded(
              child: QuestCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Qoqo',
                          style: TextStyle(
                            color: questMaroon,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (data['source'] == 'AI') ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.auto_awesome,
                            size: 13,
                            color: questGold,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    _TypewriterText(
                      key: ValueKey('reply-${turn.id}-${turn.altOffset}'),
                      text: qoqoReply,
                      completed: turn.typed,
                      onDone: () {
                        if (!mounted || turn.typed) return;
                        setState(() => turn.typed = true);
                        _scrollToBottom();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (turn.typed) ...[
          const SizedBox(height: 12),
          QuestReveal(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (primary.isNotEmpty)
                  for (var i = 0; i < primary.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    ExperienceCard(
                      item: Experience(primary[i]['experience'] as Json),
                      reason: primary[i]['reason'] as String,
                      onTap: () => widget.onOpen(
                        Experience(primary[i]['experience'] as Json),
                        primary[i]['reason'] as String,
                      ),
                    ),
                  ]
                else
                  QuestCard(
                    child: Text(
                      data['emptyReason'] == 'FILTERS_TOO_STRICT'
                          ? 'Belum ada pengalaman yang cocok. Coba sesuaikan preferensi.'
                          : 'Katalog belum tersedia.',
                    ),
                  ),
                if (allRows.length > 2) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        side: const BorderSide(color: questBorder),
                        backgroundColor: Colors.white,
                        foregroundColor: questBrown,
                      ),
                      onPressed: () {
                        setState(() {
                          turn.altOffset =
                              (turn.altOffset + 2) % allRows.length;
                          turn.typed = false;
                        });
                        _scrollToBottom();
                      },
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text(
                        'Cari alternatif lain',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                const Text(
                  'Qoqo hanya merekomendasikan tempat dari katalog terkurasi. Cek harga dan jam di lokasi.',
                  style: TextStyle(
                    color: questMuted,
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildNextScreen(BuildContext context) => RemoteContent(
    loading: const Padding(
      padding: EdgeInsets.all(16),
      child: _DiscoveryLoading(),
    ),
    future: _data,
    retry: _refresh,
    builder: (data) {
      final rows = jsonItems(data).take(3).toList();
      final selectedIndex = rows.isEmpty
          ? 0
          : _selectedNext.clamp(0, rows.length - 1);
      final selectedRow = rows.isEmpty ? null : rows[selectedIndex];
      final selectedExp = selectedRow == null
          ? null
          : Experience(selectedRow['experience'] as Json);

      return Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              children: [
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    QuestArt('qoqo', width: 62, height: 72),
                    SizedBox(width: 12),
                    Expanded(
                      child: QuestCard(
                        padding: EdgeInsets.all(14),
                        child: Text(
                          'Mantap! Kalau masih ada waktu, ini ide penemuan berikutnya buatmu.',
                          style: TextStyle(
                            color: questBrown,
                            fontSize: 13.5,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Habis ini, lanjut ke mana?',
                  style: Theme.of(
                    context,
                  ).textTheme.headlineSmall?.copyWith(color: questBrown),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Dipilih dari katalog dan preferensi perjalananmu.',
                  style: TextStyle(color: questMuted, fontSize: 13),
                ),
                const SizedBox(height: 14),
                if (rows.isEmpty)
                  QuestCard(
                    child: Text(
                      data['emptyReason'] == 'FILTERS_TOO_STRICT'
                          ? 'Belum ada pengalaman yang cocok. Coba sesuaikan preferensi.'
                          : 'Katalog belum tersedia.',
                    ),
                  )
                else
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    Builder(
                      builder: (context) {
                        final exp = Experience(rows[i]['experience'] as Json);
                        final isSelected = i == selectedIndex;
                        return InkWell(
                          onTap: () => setState(() => _selectedNext = i),
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: isSelected ? questMaroon : questBorder,
                                width: isSelected ? 2 : 1,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0xffdec9ac),
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 68,
                                  height: 68,
                                  decoration: BoxDecoration(
                                    color: questCream,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: exp.isCoto
                                      ? const Padding(
                                          padding: EdgeInsets.all(6),
                                          child: QuestArt('coto-card'),
                                        )
                                      : CatalogImages(
                                          id: exp.id,
                                          compact: true,
                                          fallback: ExperienceCategoryIcon(
                                            category: exp.category,
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        categoryLabels[exp.category] ??
                                            exp.category,
                                        style: const TextStyle(
                                          color: questMaroon,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        exp.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(color: questBrown),
                                      ),
                                      Text(
                                        [
                                          if (rows[i]['distanceKm'] != null)
                                            '±${rows[i]['distanceKm']} km',
                                          if (exp.duration != null)
                                            exp.durationText,
                                          if (exp.area != null) exp.area!,
                                        ].join(' · '),
                                        style: const TextStyle(
                                          color: questMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                      if (exp.collectible['name'] != null)
                                        Text(
                                          'Stamp: ${exp.collectible['name']}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: questMuted,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  const Icon(
                                    Icons.check_circle,
                                    color: questMaroon,
                                    size: 20,
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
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
              minimum: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (selectedExp != null && selectedRow != null)
                    FilledButton(
                      onPressed: () => widget.onOpen(
                        selectedExp,
                        selectedRow['reason'] as String,
                      ),
                      child: Text(
                        'Jelajahi ${selectedExp.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _refresh,
                          child: const Text('Alternatif'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Nanti saja'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Melewati rekomendasi tidak mengurangi progresmu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: questMuted, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    if (widget.ask) return _buildAskScreen(context);
    if (widget.next) return _buildNextScreen(context);

    return RefreshIndicator(
      onRefresh: () async {
        _refresh();
        await _data.catchError((Object _) => <String, dynamic>{});
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          RemoteContent(
            loading: const _DiscoveryLoading(),
            future: _data,
            retry: _refresh,
            builder: (data) {
              final rows = jsonItems(data);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (data['fallbackReason'] != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: questCream.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: questBorder),
                      ),
                      child: const Text(
                        'Qoqo sedang tidak tersedia. Rekomendasi memakai aturan katalog.',
                        style: TextStyle(color: questMuted, fontSize: 12.5),
                      ),
                    ),
                  if (rows.isNotEmpty)
                    _hero(rows.first)
                  else
                    QuestCard(
                      child: Text(
                        data['emptyReason'] == 'FILTERS_TOO_STRICT'
                            ? 'Belum ada pengalaman yang cocok. Coba sesuaikan preferensi.'
                            : 'Katalog belum tersedia.',
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const QuestArt('qoqo', width: 70, height: 80),
              const SizedBox(width: 12),
              Expanded(
                child: QuestCard(
                  padding: EdgeInsets.zero,
                  child: InkWell(
                    onTap: _openAsk,
                    borderRadius: BorderRadius.circular(18),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Punya waktu berapa lama? Tanya aku, ya.',
                              style: TextStyle(
                                color: questBrown,
                                fontSize: 13.5,
                                height: 1.35,
                              ),
                            ),
                          ),
                          SizedBox(width: 6),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: questMuted,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _qoqoQuickPrompts.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  _quickPromptChip(
                    _qoqoQuickPrompts[i],
                    () => _openAsk(_qoqoQuickPrompts[i]),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            children: [
              TextButton.icon(
                onPressed: widget.onPreferences,
                icon: const Icon(Icons.tune, size: 17),
                label: const Text('Preferensi'),
              ),
              TextButton.icon(
                onPressed: _locating ? null : _useLocation,
                icon: const Icon(Icons.location_on_outlined, size: 17),
                label: Text(_locating ? 'Mencari lokasi…' : 'Gunakan lokasi'),
              ),
              if (_location != null)
                TextButton(
                  onPressed: () {
                    _location = null;
                    _refresh();
                  },
                  child: const Text('Lepas lokasi'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Jelajahi per kategori',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(color: questBrown),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final category in categoryLabels.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      avatar: _categoryIcon(category.key),
                      label: Text(
                        category.value,
                        style: const TextStyle(
                          color: questBrown,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: questBorder),
                      shape: const StadiumBorder(),
                      onPressed: () => widget.onExplore(category.key),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          RemoteContent(
            hideSecondaryStatus: true,
            future: _data,
            retry: _refresh,
            builder: (data) {
              final rows = jsonItems(data).skip(1);
              if (rows.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Lanjutkan eksplorasi',
                    style: Theme.of(
                      context,
                    ).textTheme.titleLarge?.copyWith(color: questBrown),
                  ),
                  for (final row in rows)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: ExperienceCard(
                        item: Experience(row['experience'] as Json),
                        reason: row['reason'] as String,
                        onTap: () => widget.onOpen(
                          Experience(row['experience'] as Json),
                          row['reason'] as String,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DiscoveryLoading extends StatelessWidget {
  const _DiscoveryLoading();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Memuat rekomendasi',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 142,
          decoration: BoxDecoration(
            color: const Color(0xffe2e4e8),
            borderRadius: BorderRadius.circular(24),
          ),
        ),
        const SizedBox(height: 12),
        const Row(
          children: [
            QuestArt('loading-qoqo', width: 64, height: 72),
            SizedBox(width: 12),
            Expanded(
              child: QuestCard(child: Text('Sebentar, aku carikan yang pas.')),
            ),
          ],
        ),
      ],
    ),
  );
}

class _TypingIndicator extends StatefulWidget {
  const _TypingIndicator();

  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return const Text(
        'Qoqo sedang mengetik…',
        style: TextStyle(color: questMuted, fontSize: 13),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (_, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (index) {
              final phase = ((_controller.value * 3) - index) % 3;
              final bounce = phase < 1
                  ? (1 - (phase * 2 - 1).abs()).clamp(0.0, 1.0)
                  : 0.0;
              return Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Transform.translate(
                  offset: Offset(0, -4 * bounce),
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: questMaroon.withValues(alpha: 0.35 + 0.65 * bounce),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(width: 6),
        const Text(
          'Qoqo sedang mengetik…',
          style: TextStyle(color: questMuted, fontSize: 12.5),
        ),
      ],
    );
  }
}

class _TypewriterText extends StatefulWidget {
  const _TypewriterText({
    super.key,
    required this.text,
    required this.completed,
    required this.onDone,
  });

  final String text;
  final bool completed;
  final VoidCallback onDone;

  @override
  State<_TypewriterText> createState() => _TypewriterTextState();
}

class _TypewriterTextState extends State<_TypewriterText> {
  Timer? _timer;
  int _visibleChars = 0;

  @override
  void initState() {
    super.initState();
    if (widget.completed || widget.text.isEmpty) {
      _visibleChars = widget.text.length;
      if (!widget.completed) {
        WidgetsBinding.instance.addPostFrameCallback((_) => widget.onDone());
      }
      return;
    }
    _timer = Timer.periodic(const Duration(milliseconds: 18), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _visibleChars = (_visibleChars + 2).clamp(0, widget.text.length);
      });
      if (_visibleChars >= widget.text.length) {
        timer.cancel();
        widget.onDone();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final instant =
        widget.completed || MediaQuery.disableAnimationsOf(context);
    if (instant && _visibleChars < widget.text.length) {
      _timer?.cancel();
      _visibleChars = widget.text.length;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onDone());
    }
    final shown = instant
        ? widget.text
        : widget.text.substring(0, _visibleChars.clamp(0, widget.text.length));
    final typing = !instant && _visibleChars < widget.text.length;
    return Text(
      typing ? '$shown▍' : shown,
      style: const TextStyle(color: questBrown, fontSize: 13.5, height: 1.45),
    );
  }
}

typedef PreferenceResult = ({Json preferences, Json? location});

class PreferencesScreen extends StatefulWidget {
  const PreferencesScreen({
    super.key,
    required this.api,
    this.guest,
    this.onboarding = false,
  });

  final QuestApi api;
  final Json? guest;
  final bool onboarding;

  @override
  State<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends State<PreferencesScreen> {
  late Future<Json> _initial = _load();

  Future<Json> _load() async =>
      widget.guest ?? await widget.api.get('preferences');

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.onboarding
        ? null
        : AppBar(title: const Text('Preferensi perjalanan')),
    body: SafeArea(
      child: RemoteContent(
        future: _initial,
        retry: () => setState(() {
          _initial = _load();
        }),
        builder: (initial) => _PreferencesForm(
          initial: initial,
          onboarding: widget.onboarding,
          save: (values) => widget.guest == null
              ? widget.api.send('PUT', 'preferences', body: values)
              : Future.value(values),
        ),
      ),
    ),
  );
}

class _PreferencesForm extends StatefulWidget {
  const _PreferencesForm({
    required this.initial,
    required this.save,
    required this.onboarding,
  });

  final Json initial;
  final bool onboarding;
  final Future<Json> Function(Json) save;

  @override
  State<_PreferencesForm> createState() => _PreferencesFormState();
}

class _PreferencesFormState extends State<_PreferencesForm> {
  static const _interestCards = {
    'CULINARY': ('Kuliner', 'interest-food'),
    'CRAFT': ('Kriya', 'interest-market'),
    'HERITAGE': ('Sejarah & Budaya', 'interest-heritage'),
    'SOUVENIR': ('UMKM & Oleh-oleh', 'interest-market'),
    'HIDDEN_GEM': ('Hidden Gems', 'interest-hidden'),
    'CULTURE': ('Seni & Tradisi', 'interest-culture'),
    'NATURE': ('Alam & Rekreasi', 'interest-nature'),
    'MOMENT': ('Fotografi & Momen', 'interest-photo'),
  };
  static const _durationChoices = {
    180: 'Beberapa jam',
    1440: '1 hari',
    4320: '2–3 hari',
    10080: 'Lebih dari 3 hari',
  };
  static const _budgetChoices = {50000: 'Hemat', 150000: 'Moderat'};
  static const _small = TextStyle(fontSize: 14, height: 10 / 7);
  static const _strong = TextStyle(
    fontSize: 14,
    height: 10 / 7,
    fontWeight: FontWeight.w600,
  );
  static const _caption = TextStyle(
    color: questMuted,
    fontSize: 12,
    height: 4 / 3,
  );
  static const _actionText = TextStyle(
    fontFamily: 'Poppins',
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );

  final _form = GlobalKey<FormState>();
  late final _interests = (widget.initial['interests'] as List)
      .cast<String>()
      .toSet();
  late final _duration = TextEditingController(
    text: widget.initial['durationMinutes']?.toString(),
  );
  late final _budget = TextEditingController(
    text: widget.initial['budgetMaxIdr']?.toString(),
  );
  late final _area = TextEditingController(
    text: widget.initial['area'] as String?,
  );
  late final Json _profile = Map.of(widget.initial);
  late bool _customDuration =
      _duration.text.isNotEmpty &&
      !_durationChoices.containsKey(int.tryParse(_duration.text));
  late bool _customBudget =
      _budget.text.isNotEmpty &&
      !_budgetChoices.containsKey(int.tryParse(_budget.text));
  bool _flexibleBudget = false;
  int _step = 0;
  double _stepDirection = 1;
  bool _manualArea = false;
  String? _locationIssue;
  bool _busy = false;

  @override
  void dispose() {
    _duration.dispose();
    _budget.dispose();
    _area.dispose();
    super.dispose();
  }

  String? _number(String? value, int min, int max) {
    if (value == null || value.trim().isEmpty) return null;
    final number = int.tryParse(value.trim());
    return number == null || number < min || number > max
        ? 'Masukkan angka $min sampai $max.'
        : null;
  }

  Future<void> _save({bool useLocation = false, bool skip = false}) async {
    if (_busy) return;
    final values = skip && _step == 1
        ? {...widget.initial, 'interests': _interests.toList()}
        : {
            ..._profile,
            'interests': _interests.toList(),
            'durationMinutes': int.tryParse(_duration.text.trim()),
            'budgetMaxIdr': int.tryParse(_budget.text.trim()),
            'area': skip
                ? widget.initial['area']
                : _area.text.trim().isEmpty
                ? null
                : _area.text.trim(),
          };
    setState(() => _busy = true);
    try {
      final location = useLocation ? await readDiscoveryLocation() : null;
      final saved = await widget.save(values);
      if (mounted) {
        Navigator.pop<PreferenceResult>(context, (
          preferences: saved,
          location: location,
        ));
      }
    } on QuestFailure catch (error) {
      if (!mounted) return;
      switch (error.code) {
        case 'LOCATION_SERVICE_DISABLED' || 'LOCATION_PERMISSION_DENIED':
          setState(() => _locationIssue = error.code);
        default:
          showFailure(context, error);
      }
    } on Exception catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _choice(
    String label, {
    required bool selected,
    required VoidCallback onTap,
    String? tooltip,
  }) => ChoiceChip(
    label: Text(label),
    tooltip: tooltip,
    labelStyle: TextStyle(
      fontFamily: 'Poppins',
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: selected ? Colors.white : questBrown,
    ),
    checkmarkColor: questGold,
    selectedColor: questMaroon,
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    side: BorderSide(color: selected ? questMaroon : questBorder),
    shape: const StadiumBorder(),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    selected: selected,
    onSelected: _busy
        ? null
        : (_) {
            HapticFeedback.selectionClick();
            onTap();
          },
  );

  Widget _question(String label, List<Widget> choices, {Widget? input}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: _strong),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 6, children: choices),
            if (input != null) ...[const SizedBox(height: 8), input],
          ],
        ),
      );

  Widget _select(String field, String label, Map<String, String> options) =>
      _question(label, [
        for (final option in options.entries)
          _choice(
            option.value,
            selected: _profile[field] == option.key,
            onTap: () => setState(() {
              _profile[field] = _profile[field] == option.key
                  ? null
                  : option.key;
            }),
          ),
      ]);

  void _setDuration(int? value, {bool custom = false}) {
    setState(() {
      _customDuration = custom;
      if (!custom) _duration.text = value?.toString() ?? '';
    });
  }

  void _setBudget(int? value, {bool custom = false, bool flexible = false}) {
    setState(() {
      _customBudget = custom;
      _flexibleBudget = flexible;
      if (!custom) _budget.text = value?.toString() ?? '';
    });
  }

  Widget _durationQuestion() => _question(
    'Berapa lama?',
    [
      for (final option in _durationChoices.entries)
        _choice(
          option.value,
          selected: !_customDuration && _duration.text == '${option.key}',
          onTap: () => _setDuration(option.key),
          tooltip: option.key == 10080 ? 'Hingga 7 hari' : null,
        ),
      _choice(
        'Belum menentukan',
        selected: !_customDuration && _duration.text.isEmpty,
        onTap: () => _setDuration(null),
      ),
      if (!widget.onboarding || _customDuration)
        _choice(
          'Isi sendiri',
          selected: _customDuration,
          onTap: () => _setDuration(null, custom: true),
        ),
    ],
    input: _customDuration
        ? TextFormField(
            controller: _duration,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Waktu tersedia (menit)',
            ),
            validator: (value) => _number(value, 1, 10080),
          )
        : null,
  );

  Widget _budgetQuestion() => _question(
    'Budget',
    [
      for (final option in _budgetChoices.entries)
        _choice(
          option.value,
          selected: !_customBudget && _budget.text == '${option.key}',
          onTap: () => _setBudget(option.key),
          tooltip: 'Maksimal ${rupiah(option.key)} per pengalaman',
        ),
      _choice(
        'Fleksibel',
        selected: _flexibleBudget,
        onTap: () => _setBudget(null, flexible: !_flexibleBudget),
        tooltip: 'Tanpa batas anggaran',
      ),
      _choice(
        'Isi sendiri',
        selected: _customBudget,
        onTap: () => _setBudget(null, custom: true),
      ),
    ],
    input: _customBudget
        ? TextFormField(
            controller: _budget,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Anggaran maksimum (rupiah)',
            ),
            validator: (value) => _number(value, 0, 2147483647),
          )
        : null,
  );

  Widget _interestsStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Apa yang ingin kamu jelajahi?',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          SvgPicture.asset(
            'assets/auth/qoqo.svg',
            width: 96,
            height: 96,
            excludeFromSemantics: true,
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: QuestCard(
              padding: EdgeInsets.all(12),
              child: Text(
                'Pilih beberapa yang kamu suka. Bisa diubah kapan saja.',
                style: _small,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      LayoutBuilder(
        builder: (context, constraints) => Wrap(
          spacing: 16,
          runSpacing: 10,
          children: [
            for (final category in _interestCards.entries)
              SizedBox(
                width: (constraints.maxWidth - 16) / 2,
                child: _InterestTile(
                  label: category.value.$1,
                  art: category.value.$2,
                  selected: _interests.contains(category.key),
                  onTap: _busy
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            if (!_interests.remove(category.key)) {
                              _interests.add(category.key);
                            }
                          });
                        },
                ),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _tripStep() => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const QuestArt('travel-qoqo', width: 60, height: 60),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: questBorder),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Isi yang kamu tahu saja. Semua opsional.',
                  style: _small,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _select('travelerType', 'Kamu siapa?', {
          'FIRST_TIME': 'Wisatawan pertama kali',
          'RETURNING': 'Pernah berkunjung',
          'LOCAL': 'Warga lokal',
        }),
        _durationQuestion(),
        _budgetQuestion(),
        _select('partyType', 'Pergi dengan', {
          'SOLO': 'Sendiri',
          'COUPLE': 'Pasangan',
          'FRIENDS': 'Teman',
          'FAMILY': 'Keluarga',
        }),
        _select('travelStyle', 'Gaya jalan', {
          'PLANNED': 'Terencana',
          'FLEXIBLE': 'Fleksibel',
          'SPONTANEOUS': 'Spontan',
        }),
      ],
    ),
  );

  Widget _locationStep() {
    final denied = _locationIssue != null && !_manualArea;
    final title = _manualArea
        ? 'Atur lokasi manual'
        : denied
        ? 'Lokasi belum aktif'
        : 'Temukan yang dekat denganmu';
    final message = _manualArea
        ? 'Tulis area yang ingin kamu jelajahi.'
        : denied
        ? 'Tidak apa-apa. Pilih area sendiri dan rekomendasi tetap jalan.'
        : 'Lokasi dipakai untuk mengurutkan rekomendasi. Sifatnya opsional.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Image.asset(
            'assets/quest/onboarding-location.png',
            height: _manualArea ? 144 : 260,
            width: 260,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: questMuted, fontSize: 16, height: 1.5),
        ),
        if (!denied && !_manualArea)
          for (final label in const [
            'Rekomendasi sesuai jarak',
            'Area bisa diatur manual',
            'Tidak melacak lokasi terus-menerus',
          ])
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                children: [
                  const QuestArt('check-gold', width: 20, height: 20),
                  const SizedBox(width: 12),
                  Expanded(child: Text(label, style: _small)),
                ],
              ),
            ),
        if (_manualArea) ...[
          const SizedBox(height: 18),
          TextField(
            controller: _area,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Area pilihan'),
          ),
        ],
      ],
    );
  }

  void _moveTo(int step) {
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();
    setState(() {
      _stepDirection = step > _step ? 1 : -1;
      _step = step;
    });
  }

  void _advance() {
    if (_step == 1 && !_form.currentState!.validate()) return;
    _moveTo(_step + 1);
  }

  void _back() {
    if (_manualArea && _step == 2) {
      FocusScope.of(context).unfocus();
      setState(() => _manualArea = false);
    } else if (_step > 0) {
      _moveTo(_step - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);
    final actionLabel = _busy
        ? 'Memproses…'
        : switch (_step) {
            0 when _interests.isNotEmpty =>
              'Lanjut (${_interests.length} dipilih)',
            0 || 1 => 'Lanjut',
            _ when _manualArea => 'Simpan preferensi',
            _ when _locationIssue != null => 'Pilih Area Manual',
            _ => 'Aktifkan Lokasi',
          };
    return PopScope(
      canPop: !_busy && _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _back();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Langkah ${_step + 1} dari 3', style: _caption),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 10,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xffe5e7eb),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: TweenAnimationBuilder<double>(
                            duration: motion,
                            curve: Curves.easeOutCubic,
                            tween: Tween(end: (_step + 1) / 4),
                            builder: (context, value, child) =>
                                FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: value,
                                  heightFactor: 1,
                                  child: child,
                                ),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xfff2b705),
                                    Color(0xffc2400d),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (_step > 0)
                  IconButton(
                    tooltip: 'Kembali',
                    onPressed: _busy ? null : _back,
                    icon: SvgPicture.asset(
                      'assets/auth/back.svg',
                      width: 20,
                      height: 20,
                      excludeFromSemantics: true,
                    ),
                  )
                else
                  const SizedBox(width: 40),
                TextButton(
                  style: TextButton.styleFrom(textStyle: _actionText),
                  onPressed: _busy
                      ? null
                      : () {
                          if (widget.onboarding || _step == 2) {
                            _save(skip: widget.onboarding);
                          } else {
                            _advance();
                          }
                        },
                  child: const Text('Lewati'),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              key: ValueKey(_step),
              padding: _step == 2
                  ? const EdgeInsets.symmetric(horizontal: 24, vertical: 8)
                  : const EdgeInsets.fromLTRB(16, 4, 16, 8),
              children: [
                QuestReveal(
                  travel: Offset(24 * _stepDirection, 0),
                  child: switch (_step) {
                    0 => _interestsStep(),
                    1 => _tripStep(),
                    _ => _locationStep(),
                  },
                ),
              ],
            ),
          ),
          SafeArea(
            minimum: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(textStyle: _actionText),
                  onPressed: _busy
                      ? null
                      : _step < 2
                      ? _advance
                      : _locationIssue != null && !_manualArea
                      ? () => setState(() => _manualArea = true)
                      : () => _save(useLocation: !_manualArea),
                  child: Semantics(
                    label: actionLabel,
                    excludeSemantics: true,
                    child: AnimatedSwitcher(
                      duration: motion,
                      child: Text(actionLabel, key: ValueKey(actionLabel)),
                    ),
                  ),
                ),
                if (_step == 2 &&
                    !_manualArea &&
                    (_locationIssue == null || !kIsWeb))
                  const SizedBox(height: 8),
                if (_step == 2 &&
                    !_manualArea &&
                    _locationIssue != null &&
                    !kIsWeb)
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () async {
                            final opened =
                                _locationIssue == 'LOCATION_SERVICE_DISABLED'
                                ? await Geolocator.openLocationSettings()
                                : await Geolocator.openAppSettings();
                            if (mounted && opened) {
                              setState(() => _locationIssue = null);
                            }
                          },
                    child: const Text('Buka Pengaturan'),
                  )
                else if (_step == 2 && !_manualArea && _locationIssue == null)
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _manualArea = true),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      minimumSize: const Size(0, 48),
                      textStyle: _actionText,
                    ),
                    child: const Text('Atur Lokasi Manual'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InterestTile extends StatelessWidget {
  const _InterestTile({
    required this.label,
    required this.art,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String art;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: motion,
        decoration: BoxDecoration(
          color: selected ? const Color(0xfffde5ae) : Colors.white,
          borderRadius: radius,
          border: Border.all(
            color: selected ? questMaroon : questBorder,
            width: selected ? 2 : 1,
          ),
          boxShadow: const [
            BoxShadow(color: Color(0xffdec9ac), offset: Offset(0, 3)),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 112),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    scale: selected ? 1.08 : 1,
                    duration: motion,
                    curve: Curves.easeOutBack,
                    child: QuestArt(art, width: 52, height: 52),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: _PreferencesFormState._strong,
                  ),
                  if (!selected)
                    const Text(
                      'Ketuk untuk pilih',
                      style: _PreferencesFormState._caption,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

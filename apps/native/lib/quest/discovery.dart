import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'api.dart';
import 'catalog.dart';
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
  });

  final QuestApi api;
  final void Function(Experience, String) onOpen;
  final ValueChanged<String?> onExplore;
  final VoidCallback onPreferences;
  final bool next;
  final bool ask;
  final Json? guestPreferences;
  final Json? initialLocation;

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  final _prompt = TextEditingController();
  String? _submitted;
  late Json? _location = widget.initialLocation;
  bool _locating = false;
  late Future<Json> _data = _load();

  Future<Json> _load() => widget.api.send(
    'POST',
    widget.next ? 'discovery/next' : 'discovery',
    body: {
      if (widget.guestPreferences != null)
        'preferences': widget.guestPreferences,
      if (_submitted != null) 'prompt': _submitted,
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
    super.dispose();
  }

  void _refresh() => setState(() {
    _data = _load();
  });

  void _submit() {
    FocusScope.of(context).unfocus();
    _submitted = _prompt.text.trim();
    _refresh();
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

  void _openAsk() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Ask Qoqo')),
          body: DiscoveryScreen(
            api: widget.api,
            ask: true,
            guestPreferences: widget.guestPreferences,
            initialLocation: _location,
            onOpen: widget.onOpen,
            onExplore: widget.onExplore,
            onPreferences: widget.onPreferences,
          ),
        ),
      ),
    );
  }

  Widget _hero(Json row) {
    final item = Experience(row['experience'] as Json);
    return QuestCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (item.isCoto)
            const DecoratedBox(
              decoration: BoxDecoration(
                color: Color(0xfffbe5ab),
                borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
              ),
              child: QuestArt('coto-card', height: 132),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (item.isDemo) const SimulationLabel(),
                Text(
                  item.name,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text('${item.durationText} · ${item.price}'),
                if (row['distanceKm'] != null)
                  Text('±${row['distanceKm']} km (garis lurus)'),
                const SizedBox(height: 8),
                Text(row['reason'] as String),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => widget.onOpen(item, row['reason'] as String),
                  child: const Text('Jelajahi sekarang'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () async {
      _refresh();
      await _data.catchError((Object _) => <String, dynamic>{});
    },
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        if (widget.next) ...[
          const Row(
            children: [
              QuestArt('qoqo', width: 72, height: 84),
              SizedBox(width: 12),
              Expanded(
                child: QuestCard(
                  child: Text('Kalau masih ada waktu, ini ide berikutnya.'),
                ),
              ),
            ],
          ),
          Text(
            'Lanjut ke mana?',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
        ],
        if (widget.ask && _submitted?.isNotEmpty == true)
          Align(
            alignment: Alignment.centerRight,
            child: Card(
              color: questMaroon,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  _submitted!,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        if (!widget.ask || _submitted?.isNotEmpty == true)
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
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Qoqo sedang tidak tersedia. Rekomendasi memakai aturan katalog.',
                      ),
                    ),
                  if (rows.isNotEmpty)
                    widget.next || widget.ask
                        ? ExperienceCard(
                            item: Experience(rows.first['experience'] as Json),
                            reason: rows.first['reason'] as String,
                            onTap: () => widget.onOpen(
                              Experience(rows.first['experience'] as Json),
                              rows.first['reason'] as String,
                            ),
                          )
                        : _hero(rows.first)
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
        if (!widget.next)
          Row(
            children: [
              const QuestArt('qoqo', width: 76, height: 86),
              const SizedBox(width: 12),
              Expanded(
                child: QuestCard(
                  child: widget.ask
                      ? TextField(
                          controller: _prompt,
                          maxLength: 500,
                          onSubmitted: (_) => _submit(),
                          textInputAction: TextInputAction.send,
                          decoration: InputDecoration(
                            labelText: 'Tanya Qoqo',
                            hintText: 'Kuliner khas dengan waktu 1 jam?',
                            counterText: '',
                            border: InputBorder.none,
                            suffixIcon: IconButton(
                              onPressed: _submit,
                              tooltip: 'Kirim pertanyaan',
                              icon: const Icon(Icons.arrow_upward),
                            ),
                          ),
                        )
                      : InkWell(
                          onTap: _openAsk,
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                              'Punya waktu berapa lama? Tanya aku, ya.',
                            ),
                          ),
                        ),
                ),
              ),
            ],
          ),
        if (!widget.next && !widget.ask)
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: widget.onPreferences,
                icon: const Icon(Icons.tune),
                label: const Text('Preferensi'),
              ),
              TextButton.icon(
                onPressed: _locating ? null : _useLocation,
                icon: const Icon(Icons.location_on_outlined),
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
        if (!widget.next && !widget.ask)
          Text(
            'Jelajahi per kategori',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        const SizedBox(height: 8),
        if (!widget.next && !widget.ask)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final category in categoryLabels.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      label: Text(category.value),
                      onPressed: () => widget.onExplore(category.key),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        if (!widget.ask || _submitted?.isNotEmpty == true)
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
                    style: Theme.of(context).textTheme.titleLarge,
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
        if (widget.next)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Nanti saja'),
          ),
      ],
    ),
  );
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
  static const _interestArt = {
    'CULINARY': 'interest-food',
    'HERITAGE': 'interest-heritage',
    'CRAFT': 'interest-market',
    'SOUVENIR': 'interest-market',
    'NATURE': 'interest-nature',
    'HIDDEN_GEM': 'interest-hidden',
    'CULTURE': 'interest-culture',
    'MOMENT': 'interest-photo',
  };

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
  int _step = 0;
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

  Widget _select(String field, String label, Map<String, String> options) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final option in options.entries)
                  ChoiceChip(
                    label: Text(option.value),
                    selected: _profile[field] == option.key,
                    onSelected: (selected) => setState(() {
                      _profile[field] = selected ? option.key : null;
                    }),
                  ),
              ],
            ),
          ],
        ),
      );

  Widget _interestsStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Apa yang ingin kamu jelajahi?',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          const QuestArt('qoqo', width: 72, height: 84),
          const SizedBox(width: 12),
          const Expanded(
            child: QuestCard(
              child: Text(
                'Pilih beberapa yang kamu suka. Bisa diubah kapan saja.',
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, constraints) => Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final category in categoryLabels.entries)
              SizedBox(
                width: (constraints.maxWidth - 12) / 2,
                child: _InterestTile(
                  label: category.value,
                  art: _interestArt[category.key]!,
                  selected: _interests.contains(category.key),
                  onTap: () => setState(() {
                    if (!_interests.remove(category.key)) {
                      _interests.add(category.key);
                    }
                  }),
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
        const Row(
          children: [
            QuestArt('travel-qoqo', width: 56, height: 60),
            SizedBox(width: 12),
            Expanded(
              child: QuestCard(
                padding: EdgeInsets.all(12),
                child: Text('Isi yang kamu tahu saja. Semua opsional.'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _select('travelerType', 'Kamu siapa?', {
          'FIRST_TIME': 'Wisatawan pertama kali',
          'RETURNING': 'Pernah berkunjung',
          'LOCAL': 'Warga lokal',
        }),
        TextFormField(
          controller: _duration,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Waktu tersedia (menit)',
          ),
          validator: (value) => _number(value, 1, 10080),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _budget,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Anggaran maksimum (rupiah)',
          ),
          validator: (value) => _number(value, 0, 2147483647),
        ),
        const SizedBox(height: 12),
        _select('partyType', 'Pergi dengan', {
          'SOLO': 'Sendiri',
          'COUPLE': 'Pasangan',
          'FRIENDS': 'Teman',
          'FAMILY': 'Keluarga',
        }),
        _select('travelStyle', 'Gaya jalan', {
          'SPONTANEOUS': 'Spontan',
          'FLEXIBLE': 'Fleksibel',
          'PLANNED': 'Terencana',
        }),
      ],
    ),
  );

  Widget _locationStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_locationIssue != null && !_manualArea)
        const QuestFeedback(
          art: 'location-qoqo',
          title: 'Lokasi belum aktif',
          message:
              'Tidak apa-apa. Pilih area sendiri dan rekomendasi tetap jalan.',
        )
      else
        const QuestFeedback(
          art: 'location-qoqo',
          title: 'Temukan yang dekat denganmu',
          message:
              'Lokasi dipakai untuk mengurutkan rekomendasi. Sifatnya opsional.',
        ),
      if (_locationIssue == null && !_manualArea)
        for (final label in [
          'Rekomendasi sesuai jarak',
          'Perkiraan waktu tempuh',
          'Tidak melacak lokasi terus-menerus',
        ])
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
            child: Row(
              children: [
                const QuestArt('check-gold', width: 20, height: 20),
                const SizedBox(width: 12),
                Expanded(child: Text(label)),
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

  void _advance() {
    if (_step == 1 && !_form.currentState!.validate()) return;
    setState(() => _step++);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Langkah ${_step + 1} dari 3'),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: (_step + 1) / 3,
                    minHeight: 9,
                    borderRadius: BorderRadius.circular(20),
                    color: questGold,
                  ),
                ],
              ),
            ),
            if (_step > 0)
              TextButton(
                onPressed: _busy ? null : () => setState(() => _step--),
                child: const Text('Kembali'),
              ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () {
                      if (widget.onboarding || _step == 2) {
                        _save(skip: widget.onboarding);
                      } else {
                        if (_step == 1 && !_form.currentState!.validate()) {
                          return;
                        }
                        setState(() => _step++);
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
          padding: const EdgeInsets.all(16),
          children: [
            QuestReveal(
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
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: _busy
                  ? null
                  : _step < 2
                  ? _advance
                  : _locationIssue != null && !_manualArea
                  ? () => setState(() => _manualArea = true)
                  : () => _save(useLocation: !_manualArea),
              child: Text(
                _busy
                    ? 'Memproses…'
                    : switch (_step) {
                        0 when _interests.isNotEmpty =>
                          'Lanjut (${_interests.length} dipilih)',
                        0 || 1 => 'Lanjut',
                        _ when _manualArea => 'Simpan preferensi',
                        _ when _locationIssue != null => 'Pilih Area Manual',
                        _ => 'Aktifkan Lokasi',
                      },
              ),
            ),
            if (_step == 2 && !_manualArea && _locationIssue != null && !kIsWeb)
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
                child: const Text('Atur Lokasi Manual'),
              ),
          ],
        ),
      ),
    ],
  );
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
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: selected ? const Color(0xfffbe5ab) : Colors.white,
          borderRadius: radius,
          border: Border.all(color: selected ? questMaroon : questBorder),
          boxShadow: const [
            BoxShadow(color: Color(0xffdec9ac), offset: Offset(0, 3)),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              child: Column(
                children: [
                  QuestArt(art, width: 56, height: 56),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    selected ? 'Dipilih' : 'Ketuk untuk pilih',
                    style: const TextStyle(color: questMuted, fontSize: 12),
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

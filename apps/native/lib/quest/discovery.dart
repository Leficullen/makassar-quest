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

class DiscoveryScreen extends StatefulWidget {
  const DiscoveryScreen({
    super.key,
    required this.api,
    required this.onOpen,
    required this.onExplore,
    required this.onPreferences,
    this.next = false,
    this.guestPreferences,
  });

  final QuestApi api;
  final void Function(Experience, String) onOpen;
  final ValueChanged<String?> onExplore;
  final VoidCallback onPreferences;
  final bool next;
  final Json? guestPreferences;

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  final _prompt = TextEditingController();
  String? _submitted;
  Json? _location;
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
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const QuestFailure(
          'Lokasi perangkat mati. Kamu tetap bisa memilih area dari preferensi.',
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
        );
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 8),
        ),
      );
      if (!mounted) return;
      _location = {
        'latitude': (position.latitude * 1000).round() / 1000,
        'longitude': (position.longitude * 1000).round() / 1000,
      };
      _refresh();
    } on Exception catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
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
        RemoteContent(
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
            const QuestArt('qoqo', width: 86, height: 94),
            const SizedBox(width: 12),
            Expanded(
              child: QuestCard(
                child: TextField(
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
                ),
              ),
            ),
          ],
        ),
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
        Text(
          'Jelajahi per kategori',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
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
        RemoteContent(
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
      ],
    ),
  );
}

class PreferencesScreen extends StatefulWidget {
  const PreferencesScreen({super.key, required this.api, this.guest});

  final QuestApi api;
  final Json? guest;

  @override
  State<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends State<PreferencesScreen> {
  late Future<Json> _initial = _load();

  Future<Json> _load() async =>
      widget.guest ?? await widget.api.get('preferences');

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Preferensi perjalanan')),
    body: RemoteContent(
      future: _initial,
      retry: () => setState(() {
        _initial = _load();
      }),
      builder: (initial) => _PreferencesForm(
        initial: initial,
        save: (values) => widget.guest == null
            ? widget.api.send('PUT', 'preferences', body: values)
            : Future.value(values),
      ),
    ),
  );
}

class _PreferencesForm extends StatefulWidget {
  const _PreferencesForm({required this.initial, required this.save});

  final Json initial;
  final Future<Json> Function(Json) save;

  @override
  State<_PreferencesForm> createState() => _PreferencesFormState();
}

class _PreferencesFormState extends State<_PreferencesForm> {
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

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final values = {
      ..._profile,
      'interests': _interests.toList(),
      'durationMinutes': int.tryParse(_duration.text.trim()),
      'budgetMaxIdr': int.tryParse(_budget.text.trim()),
      'area': _area.text.trim().isEmpty ? null : _area.text.trim(),
    };
    setState(() => _busy = true);
    try {
      final saved = await widget.save(values);
      if (mounted) Navigator.pop(context, saved);
    } on Exception catch (error) {
      if (mounted) showFailure(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _select(String field, String label, Map<String, String> options) =>
      DropdownButtonFormField<String>(
        initialValue: _profile[field] as String?,
        decoration: InputDecoration(labelText: label),
        items: [
          const DropdownMenuItem(value: null, child: Text('Lewati')),
          for (final option in options.entries)
            DropdownMenuItem(value: option.key, child: Text(option.value)),
        ],
        onChanged: _busy ? null : (value) => _profile[field] = value,
      );

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Apa yang kamu suka?',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final category in categoryLabels.entries)
              FilterChip(
                label: Text(category.value),
                selected: _interests.contains(category.key),
                onSelected: _busy
                    ? null
                    : (checked) => setState(() {
                        if (checked) {
                          _interests.add(category.key);
                        } else {
                          _interests.remove(category.key);
                        }
                      }),
              ),
          ],
        ),
        const SizedBox(height: 12),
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
        TextFormField(
          controller: _area,
          maxLength: 100,
          decoration: const InputDecoration(
            labelText: 'Area pilihan',
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        _select('travelerType', 'Jenis wisatawan', {
          'FIRST_TIME': 'Pertama kali',
          'RETURNING': 'Pernah berkunjung',
          'LOCAL': 'Warga lokal',
        }),
        const SizedBox(height: 12),
        _select('partyType', 'Teman perjalanan', {
          'SOLO': 'Sendiri',
          'COUPLE': 'Berdua',
          'FAMILY': 'Keluarga',
          'FRIENDS': 'Teman',
        }),
        const SizedBox(height: 12),
        _select('travelStyle', 'Gaya perjalanan', {
          'SPONTANEOUS': 'Spontan',
          'FLEXIBLE': 'Fleksibel',
          'PLANNED': 'Terencana',
        }),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Menyimpan…' : 'Simpan preferensi'),
        ),
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Lewati'),
        ),
      ],
    ),
  );
}

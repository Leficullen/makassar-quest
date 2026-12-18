import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'api.dart';
import 'components.dart';

const mapsEnabled = bool.fromEnvironment('GOOGLE_MAPS_ENABLED');

class Experience {
  Experience(this.data);

  final Json data;
  String get id => data['id'] as String;
  String get name => data['name'] as String;
  String get category => data['category'] as String;
  String get description => data['description'] as String;
  String? get area => data['area'] as String?;
  int? get duration => data['durationMinutes'] as int?;
  int? get minPrice => data['priceMinIdr'] as int?;
  int? get maxPrice => data['priceMaxIdr'] as int?;
  bool get isDemo => data['isDemo'] as bool;
  bool get isCoto => data['imageAsset'] == 'demo/coto.webp';
  Json get collectible => data['collectible'] as Json;
  LatLng? get location {
    final coordinates = data['location'] as Json?;
    if (coordinates == null) return null;
    return LatLng(
      (coordinates['latitude'] as num).toDouble(),
      (coordinates['longitude'] as num).toDouble(),
    );
  }

  String get price {
    final max = maxPrice;
    final min = minPrice;
    if (max == null) {
      return min == null ? 'Belum diketahui' : 'Mulai ${rupiah(min)}';
    }
    return min == null || min == max
        ? rupiah(max)
        : '${rupiah(min)}–${rupiah(max)}';
  }

  String get durationText =>
      duration == null ? 'Belum diketahui' : '$duration menit';
}

const categoryLabels = {
  'CULINARY': 'Kuliner',
  'HERITAGE': 'Sejarah & Budaya',
  'CRAFT': 'Kriya',
  'SOUVENIR': 'Oleh-oleh',
  'NATURE': 'Wisata Alam',
  'HIDDEN_GEM': 'Hidden Gem',
  'CULTURE': 'Budaya',
  'MOMENT': 'Momen',
};

class ExperienceCard extends StatelessWidget {
  const ExperienceCard({
    super.key,
    required this.item,
    required this.onTap,
    this.reason,
  });

  final Experience item;
  final VoidCallback onTap;
  final String? reason;

  @override
  Widget build(BuildContext context) => QuestCard(
    padding: EdgeInsets.zero,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 75,
              height: 75,
              decoration: BoxDecoration(
                color: questCream,
                borderRadius: BorderRadius.circular(12),
              ),
              child: item.isCoto
                  ? const Padding(
                      padding: EdgeInsets.all(7),
                      child: QuestArt('coto-card'),
                    )
                  : _CategoryIcon(category: item.category),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.isDemo) const SimulationLabel(),
                  Text(
                    item.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    [
                      categoryLabels[item.category] ?? item.category,
                      if (item.duration != null) item.durationText,
                      if (item.area != null) item.area!,
                    ].join(' · '),
                  ),
                  if (reason != null)
                    Text(reason!, style: const TextStyle(color: questMuted)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    ),
  );
}

class _CategoryIcon extends StatelessWidget {
  const _CategoryIcon({required this.category});
  final String category;

  @override
  Widget build(BuildContext context) => Icon(
    switch (category) {
      'CULINARY' => Icons.restaurant_outlined,
      'CULTURE' || 'HERITAGE' => Icons.account_balance_outlined,
      'NATURE' => Icons.park_outlined,
      'CRAFT' || 'SOUVENIR' => Icons.storefront_outlined,
      _ => Icons.explore_outlined,
    },
    size: 32,
    color: questMaroon,
  );
}

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({
    super.key,
    required this.api,
    required this.open,
    this.initialCategory,
  });

  final QuestApi api;
  final ValueChanged<Experience> open;
  final String? initialCategory;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  late String? _category = widget.initialCategory;
  bool _map = false;
  late Future<List<Json>> _categories = widget.api
      .get('categories')
      .then(jsonItems);
  late Future<List<Experience>> _items = _load();

  Future<List<Experience>> _load() => widget.api
      .get('experiences', {
        if (_search.text.trim().isNotEmpty) 'q': _search.text.trim(),
        'category': ?_category,
      })
      .then((data) => jsonItems(data).map(Experience.new).toList());

  void _reload() => setState(() {
    _items = _load();
  });

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Widget _chip(String label, String? value) => ChoiceChip(
    label: Text(label),
    selected: _category == value,
    onSelected: (_) {
      _category = value;
      _reload();
    },
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _search,
          maxLength: 100,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Cari tempat, kuliner, oleh-oleh',
            prefixIcon: Padding(
              padding: EdgeInsets.all(12),
              child: QuestArt('search', width: 20, height: 20),
            ),
            counterText: '',
          ),
          onChanged: (_) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 300), _reload);
          },
          onSubmitted: (_) {
            _debounce?.cancel();
            _reload();
          },
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: RemoteContent(
            future: _categories,
            retry: () => setState(() {
              _categories = widget.api.get('categories').then(jsonItems);
            }),
            builder: (rows) => ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _chip('Semua', null),
                for (final row in rows)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _chip(row['label'] as String, row['code'] as String),
                  ),
              ],
            ),
          ),
        ),
        if (mapsEnabled)
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Peta'),
                selected: _map,
                onSelected: (_) => setState(() => _map = true),
              ),
              ChoiceChip(
                label: const Text('Daftar'),
                selected: !_map,
                onSelected: (_) => setState(() => _map = false),
              ),
            ],
          ),
        const SizedBox(height: 8),
        Expanded(
          child: RemoteContent(
            future: _items,
            retry: _reload,
            builder: (items) {
              if (items.isEmpty) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(8, 22, 8, 16),
                  children: [
                    const QuestFeedback(
                      art: 'empty-search',
                      title: 'Belum ada yang cocok',
                      message:
                          'Coba kata kunci lain atau pilih semua kategori.',
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: () {
                        _search.clear();
                        _category = null;
                        _reload();
                      },
                      child: const Text('Atur Ulang Filter'),
                    ),
                  ],
                );
              }
              if (_map) return _CatalogMap(items: items, open: widget.open);
              return RefreshIndicator(
                onRefresh: () async {
                  _reload();
                  await _items.catchError((Object _) => <Experience>[]);
                },
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: items.length,
                  itemBuilder: (_, index) => ExperienceCard(
                    item: items[index],
                    onTap: () => widget.open(items[index]),
                  ),
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _CatalogMap extends StatelessWidget {
  const _CatalogMap({required this.items, required this.open});

  final List<Experience> items;
  final ValueChanged<Experience> open;

  @override
  Widget build(BuildContext context) {
    final pins = items.where((item) => item.location != null).toList();
    if (pins.isEmpty) {
      return const Center(child: Text('Lokasi belum tersedia. Pilih Daftar.'));
    }
    return Stack(
      children: [
        GoogleMap(
          initialCameraPosition: CameraPosition(
            target: pins.first.location!,
            zoom: 13,
          ),
          markers: {
            for (final item in pins)
              Marker(
                markerId: MarkerId(item.id),
                position: item.location!,
                infoWindow: InfoWindow(
                  title: item.isDemo ? 'SIMULASI · ${item.name}' : item.name,
                  snippet: 'Ketuk untuk melihat detail',
                  onTap: () => open(item),
                ),
              ),
          },
          myLocationButtonEnabled: false,
          mapToolbarEnabled: false,
        ),
        if (pins.any((item) => item.isDemo))
          const Positioned(
            left: 10,
            top: 10,
            child: QuestCard(child: SimulationLabel()),
          ),
      ],
    );
  }
}

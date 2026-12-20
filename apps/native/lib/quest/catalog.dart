import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import 'api.dart';
import 'components.dart';
import 'catalog_images.dart';
import 'maps_loader.dart';
import 'map_labels.dart';
import 'navigation_route.dart';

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
  Json? get provenance => data['provenance'] as Json?;
  bool get priceEstimated => provenance?['priceEstimated'] == true;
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
    final value = min == null || min == max
        ? rupiah(max)
        : '${rupiah(min)}–${rupiah(max)}';
    return priceEstimated ? 'Perkiraan $value' : value;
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
              clipBehavior: Clip.antiAlias,
              child: item.isCoto
                  ? const Padding(
                      padding: EdgeInsets.all(7),
                      child: QuestArt('coto-card'),
                    )
                  : CatalogImages(
                      id: item.id,
                      compact: true,
                      fallback: ExperienceCategoryIcon(category: item.category),
                    ),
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

class ExperienceCategoryIcon extends StatelessWidget {
  const ExperienceCategoryIcon({
    super.key,
    required this.category,
    this.size = 42,
  });
  final String category;
  final double size;

  static Color tintFor(String category) => switch (category) {
    'CULINARY' => const Color(0xfffbe5ab),
    'HERITAGE' || 'CULTURE' => const Color(0xfff4e1cf),
    'NATURE' => const Color(0xffdcefe2),
    'CRAFT' || 'SOUVENIR' => const Color(0xfff8e3d0),
    'HIDDEN_GEM' => const Color(0xffe4ebf5),
    'MOMENT' => const Color(0xfff9e4c8),
    _ => questCream,
  };

  static String artFor(String category) => switch (category) {
    'CULINARY' => 'interest-food',
    'HERITAGE' => 'interest-heritage',
    'CULTURE' => 'interest-culture',
    'NATURE' => 'interest-nature',
    'CRAFT' || 'SOUVENIR' => 'interest-market',
    'HIDDEN_GEM' => 'interest-hidden',
    'MOMENT' => 'interest-photo',
    _ => 'interest-hidden',
  };

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: tintFor(category),
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: QuestArt(artFor(category), width: size, height: size),
      ),
    ),
  );
}

class ExperienceHeroIllustration extends StatelessWidget {
  const ExperienceHeroIllustration({
    super.key,
    required this.category,
    this.height = 240,
  });

  final String category;
  final double height;

  @override
  Widget build(BuildContext context) {
    final gradient = switch (category) {
      'NATURE' => const [Color(0xffffe2a8), Color(0xff4a88b5)],
      'CULINARY' => const [Color(0xffffe0a3), Color(0xffe8a962)],
      'CRAFT' || 'SOUVENIR' => const [Color(0xfffbe6bd), Color(0xffd79b68)],
      _ => const [Color(0xffffdaa1), Color(0xff315583)],
    };
    final centerAsset = switch (category) {
      'HERITAGE' => 'assets/launch/fort.svg',
      'CULTURE' => 'assets/launch/mosque.svg',
      'NATURE' => 'assets/launch/pinisi.svg',
      'CULINARY' => 'assets/quest/coto-detail.svg',
      'CRAFT' || 'SOUVENIR' => 'assets/launch/house.svg',
      _ => 'assets/quest/travel-qoqo.svg',
    };
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: gradient,
                ),
              ),
            ),
          ),
          const Positioned.fill(child: QuestArt('losari')),
          Padding(
            padding: const EdgeInsets.only(top: 24, bottom: 8),
            child: SvgPicture.asset(
              centerAsset,
              height: height * 0.62,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
    );
  }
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
  late bool _map = mapsReady;
  late final PageController _viewPages = PageController(
    initialPage: _map ? 0 : 1,
  );
  late Future<List<Json>> _categories = widget.api
      .get('categories')
      .then(jsonItems);
  late Future<List<Experience>> _items = _load();

  Future<List<Experience>> _load() => widget.api
      .get('experiences', {
        'limit': '50',
        if (_search.text.trim().isNotEmpty) 'q': _search.text.trim(),
        'category': ?_category,
      })
      .then((data) => jsonItems(data).map(Experience.new).toList());

  void _reload() => setState(() {
    _items = _load();
  });

  void _selectView(bool isMap) {
    if (_map == isMap) return;
    setState(() => _map = isMap);
    if (!_viewPages.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _viewPages.jumpToPage(isMap ? 0 : 1);
    } else {
      _viewPages.animateToPage(
        isMap ? 0 : 1,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _viewPages.dispose();
    super.dispose();
  }

  Widget _chip(
    String label,
    String? value, {
    bool selected = false,
    VoidCallback? onTap,
  }) => ChoiceChip(
    label: Text(label),
    avatar: selected
        ? null
        : switch (value) {
            'CULINARY' => const QuestArt(
              'map-category-food',
              width: 20,
              height: 20,
            ),
            'HERITAGE' || 'CULTURE' => const QuestArt(
              'map-category-culture',
              width: 20,
              height: 20,
            ),
            'CRAFT' || 'SOUVENIR' => const QuestArt(
              'map-category-craft',
              width: 20,
              height: 20,
            ),
            'HIDDEN_GEM' => const QuestArt(
              'map-category-hidden',
              width: 20,
              height: 20,
            ),
            _ => null,
          },
    selected: selected,
    onSelected: (_) => onTap?.call(),
    showCheckmark: true,
    checkmarkColor: questGold,
    selectedColor: questMaroon,
    backgroundColor: Colors.white,
    side: BorderSide(color: selected ? questMaroon : questBorder),
    shape: const StadiumBorder(),
    labelStyle: TextStyle(
      fontFamily: 'Poppins',
      fontWeight: FontWeight.w600,
      fontSize: 14,
      color: selected ? Colors.white : const Color(0xff4a2b1a),
    ),
  );

  Widget _viewSwitcher() => Container(
    height: 48,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: questCream,
      border: Border.all(color: questBorder),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        AnimatedAlign(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 260),
          curve: Curves.easeInOutCubic,
          alignment: _map ? Alignment.centerLeft : Alignment.centerRight,
          child: FractionallySizedBox(
            widthFactor: 0.5,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: questMaroon,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
        ),
        Row(
          children: [
            for (final isMap in [true, false])
              Expanded(
                child: Semantics(
                  selected: _map == isMap,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: _map == isMap
                          ? Colors.white
                          : questMuted,
                      textStyle: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: () => _selectView(isMap),
                    child: Text(isMap ? 'Peta' : 'Daftar'),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _controls() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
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
        if (mapsEnabled && !mapsReady)
          const Text('Peta belum tersedia. Silakan gunakan daftar.'),
        if (mapsReady) _viewSwitcher(),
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
                _chip(
                  'Semua',
                  null,
                  selected: _category == null,
                  onTap: () {
                    _category = null;
                    _reload();
                  },
                ),
                for (final row in rows)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _chip(
                      row['label'] as String,
                      row['code'] as String,
                      selected: _category == row['code'],
                      onTap: () {
                        _category = row['code'] as String;
                        _reload();
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildList(List<Experience> items, {double topPadding = 8}) =>
      RefreshIndicator(
        onRefresh: () async {
          _reload();
          await _items.catchError((Object _) => <Experience>[]);
        },
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16, topPadding, 16, 16),
          itemCount: items.length,
          itemBuilder: (_, index) => ExperienceCard(
            item: items[index],
            onTap: () => widget.open(items[index]),
          ),
          separatorBuilder: (_, _) => const SizedBox(height: 12),
        ),
      );

  Widget _emptyState({required double topPadding}) => Padding(
    padding: EdgeInsets.only(top: topPadding),
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
      children: [
        const QuestFeedback(
          art: 'empty-search',
          title: 'Belum ada yang cocok',
          message: 'Coba kata kunci lain atau pilih semua kategori.',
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
    ),
  );

  Widget _results({bool overlayControls = false}) => RemoteContent(
    future: _items,
    retry: _reload,
    builder: (items) {
      if (items.isEmpty) {
        return _emptyState(topPadding: overlayControls ? 180 : 8);
      }
      if (!mapsReady) return _buildList(items);
      return PageView(
        controller: _viewPages,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _CatalogMap(items: items, open: widget.open),
          _buildList(items, topPadding: overlayControls ? 182 : 8),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    if (mapsReady) {
      return Stack(
        children: [
          Positioned.fill(child: _results(overlayControls: true)),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: PointerInterceptor(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                decoration: BoxDecoration(
                  color: _map
                      ? Colors.transparent
                      : questSurface.withValues(alpha: 0.97),
                  border: _map
                      ? null
                      : const Border(bottom: BorderSide(color: questBorder)),
                ),
                padding: const EdgeInsets.only(bottom: 6),
                child: SafeArea(bottom: false, child: _controls()),
              ),
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        SafeArea(bottom: false, child: _controls()),
        Expanded(child: _results()),
      ],
    );
  }
}

class _CatalogMap extends StatefulWidget {
  const _CatalogMap({required this.items, required this.open});
  final List<Experience> items;
  final ValueChanged<Experience> open;

  @override
  State<_CatalogMap> createState() => _CatalogMapState();
}

class _CatalogMapState extends State<_CatalogMap> {
  String? _selectedId;
  bool _sheetExpanded = true;
  GoogleMapController? _mapController;
  bool _locating = false;
  bool _routing = false;
  bool _trackingFailed = false;
  int _navigationGeneration = 0;
  StreamSubscription<Position>? _positionSubscription;
  NavigationRoute? _route;
  LatLng? _currentPosition;
  double? _locationAccuracy;
  Map<String, BitmapDescriptor> _icons = {};
  final Map<String, BitmapDescriptor> _labelIcons = {};
  Set<String> _visibleLabels = {};
  double _cameraZoom = 13;
  int _labelGeneration = 0;
  List<Experience> get _pins => widget.items
      .where((item) => item.location != null && !item.isDemo)
      .toList();

  @override
  void initState() {
    super.initState();
    _loadIcons();
    _restoreLocationIfAllowed();
  }

  @override
  void dispose() {
    _navigationGeneration++;
    _labelGeneration++;
    _positionSubscription?.cancel();
    super.dispose();
  }

  void _stopNavigation() {
    _navigationGeneration++;
    _positionSubscription?.cancel();
    _positionSubscription = null;
    setState(() {
      _route = null;
      _routing = false;
      _trackingFailed = false;
    });
  }

  Future<void> _startNavigation(Experience destination) async {
    if (_routing || destination.location == null) return;
    final generation = ++_navigationGeneration;
    setState(() {
      _routing = true;
      _trackingFailed = false;
    });
    var gettingLocation = true;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('LOCATION_DISABLED');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        throw StateError('LOCATION_DENIED');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      final origin = LatLng(position.latitude, position.longitude);
      gettingLocation = false;
      final route = await computeNavigationRoute(origin, destination.location!);
      if (!mounted || generation != _navigationGeneration) return;
      setState(() {
        _route = route;
        _currentPosition = origin;
        _locationAccuracy = position.accuracy;
        _routing = false;
      });
      final points = [...route.points, origin, destination.location!];
      final minLat = points.map((p) => p.latitude).reduce(math.min);
      final maxLat = points.map((p) => p.latitude).reduce(math.max);
      final minLng = points.map((p) => p.longitude).reduce(math.min);
      final maxLng = points.map((p) => p.longitude).reduce(math.max);
      try {
        await _mapController?.animateCamera(
          CameraUpdate.newLatLngBounds(
            LatLngBounds(
              southwest: LatLng(minLat, minLng),
              northeast: LatLng(maxLat, maxLng),
            ),
            48,
          ),
        );
      } catch (_) {
        // The route remains usable if camera fitting is unavailable.
      }
      if (!mounted || generation != _navigationGeneration) return;
      _positionSubscription =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 10,
            ),
          ).listen(
            (update) {
              if (mounted && generation == _navigationGeneration) {
                final current = LatLng(update.latitude, update.longitude);
                setState(() {
                  _currentPosition = current;
                  _locationAccuracy = update.accuracy;
                });
                final controller = _mapController;
                if (controller != null) {
                  unawaited(
                    controller
                        .animateCamera(CameraUpdate.newLatLng(current))
                        .catchError((Object _) {}),
                  );
                }
              }
            },
            onError: (Object _) {
              if (mounted && generation == _navigationGeneration) {
                setState(() => _trackingFailed = true);
              }
            },
            onDone: () {
              if (mounted && generation == _navigationGeneration) {
                setState(() => _trackingFailed = true);
              }
            },
            cancelOnError: true,
          );
    } catch (error) {
      if (mounted && generation == _navigationGeneration) {
        setState(() {
          _routing = false;
          if (_route != null) _trackingFailed = true;
        });
        final text = gettingLocation || error.toString().contains('LOCATION_')
            ? 'Lokasi belum tersedia. Periksa izin dan layanan lokasi.'
            : 'Rute belum tersedia. Pastikan Routes API aktif dan coba lagi.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(text)));
      }
    }
  }

  Future<void> _loadIcons() async {
    final icons = <String, BitmapDescriptor>{};
    for (final name in [
      'heritage',
      'culinary',
      'craft',
      'hidden',
      'moment',
      'position',
    ]) {
      try {
        final picture = await vg.loadPicture(
          SvgAssetLoader('assets/quest/map-pin-$name.svg'),
          null,
        );
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)
          ..scale(104 / picture.size.width, 104 / picture.size.height);
        canvas.drawPicture(picture.picture);
        final image = await recorder.endRecording().toImage(104, 104);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        picture.picture.dispose();
        image.dispose();
        if (bytes != null) {
          icons[name] = BitmapDescriptor.bytes(
            bytes.buffer.asUint8List(),
            imagePixelRatio: 2,
          );
        }
      } catch (_) {
        // The default Google marker remains available if an asset fails to load.
      }
    }
    final positionLabel = await _labelledIcon('position', 'Lokasi Anda');
    if (positionLabel != null) icons['position-label'] = positionLabel;
    if (mounted) setState(() => _icons = icons);
  }

  Future<void> _restoreLocationIfAllowed() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 8),
        ),
      );
      if (!mounted || _currentPosition != null) return;
      setState(() {
        _currentPosition = LatLng(position.latitude, position.longitude);
        _locationAccuracy = position.accuracy;
      });
    } catch (_) {
      // Location stays optional until the user requests it.
    }
  }

  Future<BitmapDescriptor?> _labelledIcon(String icon, String label) async {
    try {
      final picture = await vg.loadPicture(
        SvgAssetLoader('assets/quest/map-pin-$icon.svg'),
        null,
      );
      final text = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 24,
            fontWeight: FontWeight.w600,
            color: questBrown,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: 264);
      final width = math.max(104.0, text.width + 24).ceil();
      const height = 150;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.save();
      canvas.translate((width - 104) / 2, 0);
      canvas.scale(104 / picture.size.width, 104 / picture.size.height);
      canvas.drawPicture(picture.picture);
      canvas.restore();
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 108, width.toDouble(), 38),
        const Radius.circular(12),
      );
      canvas.drawRRect(rect, Paint()..color = Colors.white);
      canvas.drawRRect(
        rect,
        Paint()
          ..color = questBorder
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      text.paint(canvas, Offset((width - text.width) / 2, 111));
      final image = await recorder.endRecording().toImage(width, height);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      picture.picture.dispose();
      image.dispose();
      if (bytes == null) return null;
      return BitmapDescriptor.bytes(
        bytes.buffer.asUint8List(),
        imagePixelRatio: 2,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _updateVisibleLabels() async {
    final generation = ++_labelGeneration;
    final visible = visibleMapLabelIds(
      _pins.map((item) => MapLabelPoint(item.id, item.location!)).toList(),
      _cameraZoom,
      selectedId: _selectedId,
    );
    if (mounted) setState(() => _visibleLabels = visible);
    for (final item in _pins.where(
      (item) => visible.contains(item.id) && !_labelIcons.containsKey(item.id),
    )) {
      final icon = await _labelledIcon(_iconFor(item.category), item.name);
      if (!mounted || generation != _labelGeneration) return;
      if (icon != null) _labelIcons[item.id] = icon;
    }
    if (mounted && generation == _labelGeneration) setState(() {});
  }

  Future<void> _showMyLocation() async {
    if (_locating || _mapController == null) return;
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Layanan lokasi tidak aktif.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        throw StateError('Izin lokasi belum diberikan.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 8),
        ),
      );
      if (!mounted) return;
      final current = LatLng(position.latitude, position.longitude);
      setState(() {
        _currentPosition = current;
        _locationAccuracy = position.accuracy;
      });
      await _mapController?.animateCamera(CameraUpdate.newLatLng(current));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Lokasi belum tersedia. Periksa izin dan coba lagi.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  String _iconFor(String category) => switch (category) {
    'HERITAGE' || 'CULTURE' => 'heritage',
    'CULINARY' => 'culinary',
    'CRAFT' || 'SOUVENIR' => 'craft',
    'MOMENT' => 'moment',
    _ => 'hidden',
  };

  Widget _mapSheet(Experience selected, double maxHeight) {
    final isIsland =
        selected.provenance?['coordinatePrecision'] == 'island_centroid';
    return PointerInterceptor(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity > 180 && _sheetExpanded) {
            setState(() => _sheetExpanded = false);
          } else if (velocity < -180 && !_sheetExpanded) {
            setState(() => _sheetExpanded = true);
          }
        },
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: [
              BoxShadow(
                color: Color(0x2e4a2b1a),
                blurRadius: 18,
                offset: Offset(0, -3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: !_sheetExpanded
                  ? InkWell(
                      onTap: () => setState(() => _sheetExpanded = true),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 44,
                              height: 5,
                              decoration: BoxDecoration(
                                color: const Color(0xffe5e7eb),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: questCream,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: CatalogImages(
                                    id: selected.id,
                                    compact: true,
                                    fallback: ExperienceCategoryIcon(
                                      category: selected.category,
                                      size: 26,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        selected.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(color: questBrown),
                                      ),
                                      Text(
                                        [
                                          categoryLabels[selected.category] ??
                                              selected.category,
                                          if (selected.area != null)
                                            selected.area!,
                                        ].join(' · '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: questMuted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    if (_route != null || _routing) {
                                      _stopNavigation();
                                    }
                                    widget.open(selected);
                                  },
                                  child: const Text('Detail'),
                                ),
                                const Icon(
                                  Icons.keyboard_arrow_up_rounded,
                                  color: questMuted,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )
                  : ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: maxHeight),
                      child: SingleChildScrollView(
                        key: ValueKey('${selected.id}-${_route != null}'),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            InkWell(
                              onTap: () =>
                                  setState(() => _sheetExpanded = false),
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                child: Center(
                                  child: Container(
                                    width: 44,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: const Color(0xffe5e7eb),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            QuestCard(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  Container(
                                    width: 68,
                                    height: 68,
                                    decoration: BoxDecoration(
                                      color: questCream,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: CatalogImages(
                                      id: selected.id,
                                      compact: true,
                                      fallback: ExperienceCategoryIcon(
                                        category: selected.category,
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
                                          categoryLabels[selected.category] ??
                                              selected.category,
                                          style: const TextStyle(
                                            color: questMaroon,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          selected.name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleMedium,
                                        ),
                                        Text(
                                          [
                                            if (selected.area != null)
                                              selected.area!,
                                            if (selected.duration != null)
                                              selected.durationText,
                                          ].join(' · '),
                                          style: const TextStyle(
                                            color: questMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (_route != null) ...[
                              Text(
                                'Rute awal · ${(_route!.distanceMeters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km · ±${math.max(1, (_route!.duration.inSeconds / 60).ceil())} menit',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: questBrown,
                                ),
                              ),
                              const SizedBox(height: 4),
                              for (final warning in _route!.warnings)
                                Text(
                                  localizeRouteWarning(warning),
                                  style: const TextStyle(
                                    color: questMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              if (_locationAccuracy != null &&
                                  _locationAccuracy!.isFinite &&
                                  _locationAccuracy! > 0)
                                Text(
                                  'Akurasi lokasi ±${_locationAccuracy!.round()} m',
                                  style: const TextStyle(
                                    color: questMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              Text(
                                _trackingFailed
                                    ? 'Pembaruan lokasi terhenti.'
                                    : 'Posisi diperbarui; rute tidak diperbarui otomatis.',
                                style: const TextStyle(
                                  color: questMuted,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            if (kIsWeb && isIsland)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 8),
                                child: Text(
                                  'Perjalanan ke pulau memerlukan penyeberangan.',
                                  style: TextStyle(
                                    color: questMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            if (kIsWeb && !isIsland) ...[
                              const Text(
                                'Titik tujuan masih perkiraan. Lokasi awal dikirim ke Google untuk menghitung rute.',
                                style: TextStyle(
                                  color: questMuted,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  onPressed: _routing
                                      ? null
                                      : _route == null
                                      ? () => _startNavigation(selected)
                                      : _stopNavigation,
                                  child: Text(
                                    _routing
                                        ? 'Menyiapkan rute…'
                                        : _route == null
                                        ? 'Lihat Rute Mobil'
                                        : 'Akhiri Navigasi',
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton(
                                  onPressed: () {
                                    if (!openGoogleMaps(selected.location!)) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Izinkan pop-up untuk membuka Google Maps.',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                  child: const Text('Buka Google Maps'),
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            SizedBox(
                              width: double.infinity,
                              child: TextButton(
                                onPressed: () {
                                  if (_route != null || _routing) {
                                    _stopNavigation();
                                  }
                                  widget.open(selected);
                                },
                                child: const Text('Lihat Detail'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pins = _pins;
    if (pins.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.only(top: 180),
          child: Text('Lokasi belum tersedia. Pilih Daftar.'),
        ),
      );
    }
    final selected =
        pins.where((item) => item.id == _selectedId).firstOrNull ?? pins.first;
    return LayoutBuilder(
      builder: (context, constraints) {
        final showSheet =
            constraints.maxHeight >= 300 &&
            MediaQuery.viewInsetsOf(context).bottom == 0;
        final maxSheetHeight = math.min(constraints.maxHeight * 0.52, 360.0);
        return Stack(
          children: [
            Positioned.fill(
              child: GoogleMap(
                style:
                    '[{"featureType":"landscape","elementType":"geometry","stylers":[{"color":"#e9efd9"}]},{"featureType":"water","elementType":"geometry","stylers":[{"color":"#bfddf2"}]},{"featureType":"road","elementType":"geometry","stylers":[{"color":"#ffffff"}]},{"featureType":"poi","stylers":[{"visibility":"off"}]},{"featureType":"transit","stylers":[{"visibility":"off"}]}]',
                initialCameraPosition: CameraPosition(
                  target: selected.location!,
                  zoom: 13,
                ),
                padding: EdgeInsets.only(
                  top: 176,
                  bottom: showSheet ? (_sheetExpanded ? 240 : 90) : 16,
                ),
                markers: {
                  for (final item in pins)
                    Marker(
                      markerId: MarkerId(item.id),
                      position: item.location!,
                      icon:
                          (_visibleLabels.contains(item.id)
                              ? _labelIcons[item.id]
                              : null) ??
                          _icons[_iconFor(item.category)] ??
                          BitmapDescriptor.defaultMarker,
                      anchor:
                          _visibleLabels.contains(item.id) &&
                              _labelIcons.containsKey(item.id)
                          ? const Offset(0.5, 104 / 150)
                          : const Offset(0.5, 1),
                      onTap: () {
                        if (_selectedId != item.id &&
                            (_route != null || _routing)) {
                          _stopNavigation();
                        }
                        setState(() {
                          _selectedId = item.id;
                          _sheetExpanded = true;
                        });
                        _updateVisibleLabels();
                      },
                    ),
                  if (_currentPosition != null)
                    Marker(
                      markerId: const MarkerId('current-position'),
                      position: _currentPosition!,
                      icon:
                          _icons['position-label'] ??
                          _icons['position'] ??
                          BitmapDescriptor.defaultMarker,
                      anchor: _icons.containsKey('position-label')
                          ? const Offset(0.5, 52 / 150)
                          : const Offset(0.5, 0.5),
                      infoWindow: const InfoWindow(title: 'Lokasi Anda'),
                    ),
                },
                polylines: {
                  if (_route != null)
                    Polyline(
                      polylineId: const PolylineId('navigation-route'),
                      points: _route!.points,
                      color: questMaroon,
                      width: 5,
                    ),
                },
                onCameraMove: (camera) => _cameraZoom = camera.zoom,
                onCameraIdle: _updateVisibleLabels,
                onMapCreated: (controller) => _mapController = controller,
                myLocationButtonEnabled: false,
                mapToolbarEnabled: false,
                zoomControlsEnabled: false,
                onTap: (_) {
                  FocusScope.of(context).unfocus();
                  if (_sheetExpanded) setState(() => _sheetExpanded = false);
                },
              ),
            ),
            if (showSheet)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 16, bottom: 12),
                      child: PointerInterceptor(
                        child: Material(
                          color: Colors.white,
                          elevation: 2,
                          shadowColor: Colors.black26,
                          shape: const CircleBorder(
                            side: BorderSide(color: questBorder),
                          ),
                          child: IconButton(
                            tooltip: 'Lokasi saya',
                            onPressed: _locating ? null : _showMyLocation,
                            icon: _locating
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.my_location,
                                    color: questMaroon,
                                  ),
                          ),
                        ),
                      ),
                    ),
                    _mapSheet(selected, maxSheetHeight),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

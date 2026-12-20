import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'api.dart';
import 'place_photo_gallery.dart';

const _catalogR2Base = String.fromEnvironment('CATALOG_R2_BASE_URL');

class CatalogImages extends StatefulWidget {
  const CatalogImages({
    super.key,
    required this.id,
    required this.fallback,
    this.compact = false,
    this.loadPlaces,
  });
  final String id;
  final Widget fallback;
  final bool compact;
  final Future<List<Json>> Function()? loadPlaces;
  @override
  State<CatalogImages> createState() => _CatalogImagesState();
}

class _CatalogImagesState extends State<CatalogImages> {
  int index = 0;
  late final _catalogManifest = rootBundle
      .loadString('assets/catalog/manifest.json')
      .then((s) => jsonDecode(s) as Map<String, dynamic>);
  @override
  void didUpdateWidget(CatalogImages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) index = 0;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _catalogManifest,
    builder: (context, snapshot) {
      final row = snapshot.data?[widget.id] as Map<String, dynamic>?;
      if (row == null) return widget.fallback;
      final exact = row['exact'] as List;
      final photos = exact.isNotEmpty ? exact : row['fallback'] as List;
      final local = photos.isEmpty
          ? widget.fallback
          : _localGallery(context, photos);
      if (exact.isEmpty && !widget.compact && widget.loadPlaces != null) {
        return PlacePhotoGallery(
          key: ValueKey(widget.id),
          load: widget.loadPlaces!,
          fallback: local,
        );
      }
      return local;
    },
  );

  Widget _localGallery(BuildContext context, List<dynamic> photos) {
    final photo =
        photos[index.clamp(0, photos.length - 1)] as Map<String, dynamic>;
    Widget image(Map<String, dynamic> item) {
      final key = item[widget.compact ? 'thumbnail' : 'cover'] as String;
      final local = Image.asset(
        'assets/$key',
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => widget.fallback,
      );
      final base = Uri.tryParse(_catalogR2Base);
      if (base == null ||
          base.scheme != 'https' ||
          base.host.isEmpty ||
          base.hasQuery ||
          base.hasFragment ||
          base.userInfo.isNotEmpty) {
        return local;
      }
      final url = '${_catalogR2Base.replaceAll(RegExp(r'/+$'), '')}/$key';
      return Image.network(
        url,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        loadingBuilder: (_, child, progress) =>
            progress == null ? child : local,
        errorBuilder: (_, _, _) => local,
      );
    }

    if (widget.compact) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            image(photo),
            if (photo['label'] != null)
              const Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: ColoredBox(
                  color: Colors.black87,
                  child: Text(
                    'Ilustrasi',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 10),
                  ),
                ),
              ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 200,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: PageView.builder(
              itemCount: photos.length,
              onPageChanged: (i) => setState(() => index = i),
              itemBuilder: (_, i) => image(photos[i] as Map<String, dynamic>),
            ),
          ),
        ),
        if (photos.length > 1) Text('${index + 1} / ${photos.length}'),
        if (photo['label'] != null)
          Text(
            photo['label'] as String,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        Text(
          photo['attribution'] as String,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        SelectableText(
          '${photo['source']}\n${photo['license']}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

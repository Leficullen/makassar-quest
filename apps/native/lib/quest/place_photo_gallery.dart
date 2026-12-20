import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'place_photo_bytes.dart'
    if (dart.library.js_interop) 'place_photo_bytes_web.dart';

typedef PlacePhotoReader = Future<Uint8List> Function(Uri uri);

class PlacePhotoGallery extends StatefulWidget {
  const PlacePhotoGallery({
    super.key,
    required this.load,
    required this.fallback,
    this.readPhoto = readPlacePhoto,
  });

  final Future<List<Json>> Function() load;
  final Widget fallback;
  final PlacePhotoReader readPhoto;

  @override
  State<PlacePhotoGallery> createState() => _PlacePhotoGalleryState();
}

class _PlacePhotoGalleryState extends State<PlacePhotoGallery> {
  bool _loading = false;
  bool _attempted = false;
  List<Json> _photos = [];

  Future<void> _load() async {
    setState(() {
      _attempted = true;
      _loading = true;
    });
    List<Json> photos = [];
    try {
      photos = (await widget.load()).take(5).where(_validPhoto).toList();
    } catch (_) {
      // Reuse the illustration or icon already visible on this screen.
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _photos = photos;
    });
  }

  bool _validPhoto(Json photo) {
    final image = _https(photo['url']);
    final source = _https(photo['googleMapsUri']);
    final authors = photo['authors'];
    return image != null &&
        image.host.endsWith('.googleusercontent.com') &&
        source != null &&
        authors is List &&
        authors.every(
          (entry) =>
              entry is Map &&
              entry['displayName'] is String &&
              (entry['displayName'] as String).isNotEmpty &&
              _https(entry['uri']) != null,
        );
  }

  static Uri? _https(Object? value) {
    final uri = value is String ? Uri.tryParse(value) : null;
    return uri != null &&
            uri.scheme == 'https' &&
            uri.host.isNotEmpty &&
            uri.userInfo.isEmpty
        ? uri
        : null;
  }

  @override
  Widget build(BuildContext context) {
    if (_photos.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          widget.fallback,
          if (_loading) ...[
            const SizedBox(height: 8),
            const ClipRRect(
              borderRadius: BorderRadius.all(Radius.circular(999)),
              child: LinearProgressIndicator(minHeight: 4),
            ),
          ] else if (!_attempted) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: const Text('Lihat foto Google Maps'),
            ),
          ],
        ],
      );
    }
    return SizedBox(
      height: 300,
      child: PageView.builder(
        itemCount: _photos.length,
        itemBuilder: (_, index) {
          final photo = _photos[index];
          return _PlacePhotoPage(
            key: ObjectKey(photo),
            photo: photo,
            readPhoto: widget.readPhoto,
            count: _photos.length,
            index: index,
            onFailure: () {
              if (mounted) {
                setState(
                  () => _photos = _photos
                      .where((item) => !identical(item, photo))
                      .toList(),
                );
              }
            },
          );
        },
      ),
    );
  }
}

class _PlacePhotoPage extends StatefulWidget {
  const _PlacePhotoPage({
    super.key,
    required this.photo,
    required this.readPhoto,
    required this.count,
    required this.index,
    required this.onFailure,
  });

  final Json photo;
  final PlacePhotoReader readPhoto;
  final int count;
  final int index;
  final VoidCallback onFailure;

  @override
  State<_PlacePhotoPage> createState() => _PlacePhotoPageState();
}

class _PlacePhotoPageState extends State<_PlacePhotoPage> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    try {
      final bytes = await widget.readPhoto(
        Uri.parse(widget.photo['url'] as String),
      );
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final image = (await codec.getNextFrame()).image;
        if (!mounted) {
          image.dispose();
          return;
        }
        setState(() => _image = image);
      } finally {
        codec.dispose();
      }
    } catch (_) {
      if (mounted) widget.onFailure();
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image == null) return const Center(child: CircularProgressIndicator());
    return ListView(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: RawImage(image: image, height: 200, fit: BoxFit.cover),
        ),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton(
              onPressed: () =>
                  launchUrl(Uri.parse(widget.photo['googleMapsUri'] as String)),
              child: const Text(
                'Google Maps',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            for (final author in widget.photo['authors'] as List)
              TextButton(
                onPressed: () => launchUrl(Uri.parse(author['uri'] as String)),
                child: Text(author['displayName'] as String),
              ),
            if (widget.count > 1) Text('${widget.index + 1} / ${widget.count}'),
          ],
        ),
      ],
    );
  }
}

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'components.dart';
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
  late final PageController _pageController = PageController();
  late final _catalogManifest = rootBundle
      .loadString('assets/catalog/manifest.json')
      .then((s) => jsonDecode(s) as Map<String, dynamic>);

  @override
  void didUpdateWidget(CatalogImages oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) {
      index = 0;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goTo(int target) {
    if (!_pageController.hasClients) return;
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _openExternal(String? rawUrl) async {
    if (rawUrl == null || rawUrl.isEmpty) return;
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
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
    final safeIndex = index.clamp(0, photos.length - 1);
    final photo = photos[safeIndex] as Map<String, dynamic>;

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
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.72),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      'Ilustrasi',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    final label = photo['label'] as String?;
    final attribution = photo['attribution'] as String?;
    final source = photo['source'] as String?;
    final license = photo['license'] as String?;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 224,
          decoration: BoxDecoration(
            color: questCream,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: questBorder),
            boxShadow: const [
              BoxShadow(color: Color(0xffdec9ac), offset: Offset(0, 3)),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              PageView.builder(
                controller: _pageController,
                itemCount: photos.length,
                onPageChanged: (i) => setState(() => index = i),
                itemBuilder: (_, i) => image(photos[i] as Map<String, dynamic>),
              ),
              if (label != null)
                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.auto_awesome,
                          size: 13,
                          color: questGold,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (photos.length > 1) ...[
                if (safeIndex > 0)
                  Positioned(
                    left: 10,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _GalleryNavButton(
                        icon: Icons.chevron_left,
                        tooltip: 'Foto sebelumnya',
                        onTap: () => _goTo(safeIndex - 1),
                      ),
                    ),
                  ),
                if (safeIndex < photos.length - 1)
                  Positioned(
                    right: 10,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _GalleryNavButton(
                        icon: Icons.chevron_right,
                        tooltip: 'Foto berikutnya',
                        onTap: () => _goTo(safeIndex + 1),
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 12,
                  left: 12,
                  right: 12,
                  child: Row(
                    children: [
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(
                            photos.length,
                            (i) => AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: i == safeIndex ? 16 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: i == safeIndex
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.62),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${safeIndex + 1} / ${photos.length}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (attribution != null || source != null || license != null) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: questCream.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: questBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (attribution != null)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1.5),
                        child: Icon(
                          Icons.photo_camera_outlined,
                          size: 13.5,
                          color: questMuted,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          attribution,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: questMuted,
                            fontSize: 11.5,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                if (source != null || license != null) ...[
                  if (attribution != null) const SizedBox(height: 4),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      if (source != null)
                        _CreditLink(
                          label: 'Sumber foto',
                          onTap: () => _openExternal(source),
                        ),
                      if (license != null)
                        _CreditLink(
                          label: 'Lisensi',
                          onTap: () => _openExternal(license),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _GalleryNavButton extends StatelessWidget {
  const _GalleryNavButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: Colors.black.withValues(alpha: 0.48),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 20, color: Colors.white),
        ),
      ),
    ),
  );
}

class _CreditLink extends StatelessWidget {
  const _CreditLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(6),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: questMaroon,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 2),
          const Icon(Icons.open_in_new, size: 12, color: questMaroon),
        ],
      ),
    ),
  );
}

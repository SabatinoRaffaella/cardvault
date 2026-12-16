import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../cache/marketplace_image_cache.dart';
import '../../../cache/artwork_activity.dart';
export '../../../cache/artwork_activity.dart' show ArtworkSurface;
import '../marketplace_image_url.dart';

/// Cache in memoria e su disco; niente precache dell'intero slider.
class MarketplaceThumbnail extends StatefulWidget {
  const MarketplaceThumbnail({
    super.key,
    required this.imageUrl,
    required this.width,
    required this.height,
    this.fallbackIcon = Icons.style_outlined,
    this.gaplessPlayback = false,
    this.decodeLogicalWidth,
    this.onError,
    this.surface = ArtworkSurface.other,
    this.selected = false,
  });

  final String imageUrl;
  final double width;
  final double height;
  final IconData fallbackIcon;
  final bool gaplessPlayback;
  final VoidCallback? onError;
  final ArtworkSurface surface;
  final bool selected;

  /// Keep the pocket's decoding budget when its scan overflows for a UI crop.
  /// Logical pixels, multiplied by DPR below and still capped at 768 pixels.
  final double? decodeLogicalWidth;

  @override
  State<MarketplaceThumbnail> createState() => _MarketplaceThumbnailState();
}

class _MarketplaceThumbnailState extends State<MarketplaceThumbnail> {
  bool _hasVisibleFrame = false;
  ArtworkWatch? _watch;
  (String, int, bool, bool, int)? _source;
  int _attempt = 0;

  @override
  void dispose() {
    _watch?.finish(cancelled: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = Center(child: Icon(widget.fallbackIcon, size: 40));
    final uri = marketplaceImageUri(widget.imageUrl);
    final pixels = ((widget.decodeLogicalWidth ?? widget.width) *
            MediaQuery.devicePixelRatioOf(context))
        .round()
        .clamp(1, 768);
    final enabled = TickerMode.valuesOf(context).enabled;
    final source =
        (uri?.toString() ?? '', pixels, enabled, widget.selected, _attempt);
    if (_source != source) {
      _source = source;
      _watch?.finish(cancelled: true);
      _watch = uri == null || !enabled
          ? null
          : ArtworkActivity.shared
              .watch(uri.toString(), widget.surface, selected: widget.selected);
    }
    final watch = _watch;
    if (uri == null) _hasVisibleFrame = false;
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: uri == null
          ? placeholder
          : Image(
              key: ValueKey(_attempt),
              image: ResizeImage.resizeIfNeeded(
                  pixels,
                  null,
                  CachedNetworkImageProvider(uri.toString(),
                      cacheManager: MarketplaceImageCache.instance)),
              fit: BoxFit.contain,
              gaplessPlayback: widget.gaplessPlayback,
              frameBuilder: (_, child, frame, synchronous) {
                // Image resets its frame counter even when retaining old pixels.
                if (synchronous || frame != null) {
                  watch?.finish();
                  _hasVisibleFrame = true;
                } else if (!widget.gaplessPlayback) {
                  _hasVisibleFrame = false;
                }
                return _hasVisibleFrame ? child : placeholder;
              },
              errorBuilder: (_, __, ___) {
                watch?.finish();
                if (widget.onError != null) {
                  widget.onError!();
                  return placeholder;
                }
                return Center(
                    child: IconButton(
                        tooltip: 'Riprova immagine',
                        onPressed: () => setState(() => _attempt++),
                        icon: const Icon(Icons.refresh)));
              },
            ),
    );
  }
}

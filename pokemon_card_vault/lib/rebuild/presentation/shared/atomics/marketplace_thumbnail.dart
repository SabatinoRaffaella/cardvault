import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../cache/marketplace_image_cache.dart';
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
  });

  final String imageUrl;
  final double width;
  final double height;
  final IconData fallbackIcon;
  final bool gaplessPlayback;
  final VoidCallback? onError;

  /// Keep the pocket's decoding budget when its scan overflows for a UI crop.
  /// Logical pixels, multiplied by DPR below and still capped at 768 pixels.
  final double? decodeLogicalWidth;

  @override
  State<MarketplaceThumbnail> createState() => _MarketplaceThumbnailState();
}

class _MarketplaceThumbnailState extends State<MarketplaceThumbnail> {
  bool _hasVisibleFrame = false;

  @override
  Widget build(BuildContext context) {
    final placeholder = Center(child: Icon(widget.fallbackIcon, size: 40));
    final uri = marketplaceImageUri(widget.imageUrl);
    if (uri == null) _hasVisibleFrame = false;
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: uri == null
          ? placeholder
          : Image(
              image: ResizeImage.resizeIfNeeded(
                  ((widget.decodeLogicalWidth ?? widget.width) *
                          MediaQuery.devicePixelRatioOf(context))
                      .round()
                      .clamp(1, 768),
                  null,
                  CachedNetworkImageProvider(uri.toString(),
                      cacheManager: MarketplaceImageCache.instance)),
              fit: BoxFit.contain,
              gaplessPlayback: widget.gaplessPlayback,
              frameBuilder: (_, child, frame, synchronous) {
                // Image resets its frame counter even when retaining old pixels.
                if (synchronous || frame != null) {
                  _hasVisibleFrame = true;
                } else if (!widget.gaplessPlayback) {
                  _hasVisibleFrame = false;
                }
                return _hasVisibleFrame ? child : placeholder;
              },
              errorBuilder: (_, __, ___) {
                widget.onError?.call();
                return placeholder;
              },
            ),
    );
  }
}

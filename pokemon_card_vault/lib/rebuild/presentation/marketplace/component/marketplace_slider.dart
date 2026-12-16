import 'dart:async';
import 'package:flutter/material.dart';
import '../../../cache/artwork_activity.dart';
import '../../../cache/marketplace_image_cache.dart';
import '../../shared/marketplace_image_url.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;

/// Contenitore mobile condiviso: costruzione lazy, nessun timer o autoplay.
class MarketplaceSlider extends StatelessWidget {
  const MarketplaceSlider({
    super.key,
    required this.title,
    required this.itemCount,
    required this.itemBuilder,
    required this.height,
    required this.emptyText,
    required this.storageKey,
    required this.tileWidth,
    required this.imageAt,
    this.isLoading = false,
    this.hasError = false,
    this.onRetry,
  });

  final String title;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double height;
  final String emptyText;
  final String storageKey;
  final double tileWidth;
  final String Function(int index) imageAt;
  final bool isLoading;
  final bool hasError;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        if (isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: LinearProgressIndicator(),
          )
        else if (hasError || itemCount == 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(emptyText),
                if (hasError && onRetry != null)
                  TextButton(onPressed: onRetry, child: const Text('Riprova')),
              ],
            ),
          )
        else
          SizedBox(
            height: height,
            child: _AheadSlider(slider: this),
          ),
      ],
    );
  }
}

class _AheadSlider extends StatefulWidget {
  const _AheadSlider({required this.slider});
  final MarketplaceSlider slider;
  @override
  State<_AheadSlider> createState() => _AheadSliderState();
}

class _AheadSliderState extends State<_AheadSlider> {
  final _scroll = ScrollController();
  VoidCallback? _cancel;
  bool _enabled = false, _forward = true;
  int _revision = 0;
  String? _last;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _enabled = TickerMode.valuesOf(context).enabled &&
        ModalRoute.isCurrentOf(context) != false;
    _schedule();
  }

  @override
  void didUpdateWidget(_AheadSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    _schedule();
  }

  void _schedule() {
    _cancel?.call();
    final revision = ++_revision;
    if (!_enabled) return;
    bool current() =>
        mounted &&
        revision == _revision &&
        _scroll.hasClients &&
        !_scroll.position.isScrollingNotifier.value;
    _cancel = ArtworkActivity.shared.whenIdle(() {
      if (!current() || !_scroll.position.hasContentDimensions) return;
      final position = _scroll.position;
      final step = widget.slider.tileWidth + 12;
      final index = _forward
          ? ((position.pixels + position.viewportDimension) / step).ceil()
          : (position.pixels / step).floor() - 1;
      if (index < 0 || index >= widget.slider.itemCount) return;
      final uri = marketplaceImageUri(widget.slider.imageAt(index));
      if (uri == null || uri.toString() == _last) return;
      _last = uri.toString();
      unawaited(MarketplaceImageCache.prepareNext(uri, current));
    });
  }

  @override
  void dispose() {
    _cancel?.call();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slider = widget.slider;
    return NotificationListener<ScrollNotification>(
      onNotification: (event) {
        if (event.depth != 0) return false;
        if (event is ScrollStartNotification) {
          _revision++;
          _cancel?.call();
          _last = null;
        } else if (event is ScrollUpdateNotification &&
            event.scrollDelta != null) {
          _forward = event.scrollDelta! > 0;
        } else if (event is ScrollEndNotification) {
          _schedule();
        }
        return false;
      },
      child: ListView.separated(
        controller: _scroll,
        key: PageStorageKey(slider.storageKey),
        primary: false,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        scrollCacheExtent: const ScrollCacheExtent.pixels(0),
        itemCount: slider.itemCount,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: slider.itemBuilder,
      ),
    );
  }
}

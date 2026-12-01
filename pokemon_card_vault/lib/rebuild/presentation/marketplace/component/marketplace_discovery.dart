import 'dart:async';

import 'package:flutter/material.dart';

import '../../../cache/marketplace_image_cache.dart';
import '../../../controller/cart_controller.dart';
import '../../../model/marketplace_discovery_state.dart';
import '../../../model/marketplace_home.dart';
import '../../shared/marketplace_image_url.dart';
import 'espansioni.dart';
import 'top_sellers.dart';

/// Presenta gli slider; caricamento e retry sono gestiti dal controller.
class MarketplaceDiscovery extends StatefulWidget {
  const MarketplaceDiscovery({
    super.key,
    required this.state,
    required this.onRetry,
    required this.onExpansionSelected,
    required this.onCardSelected,
    this.cart,
    this.onCardPaletteSelected,
  });

  final MarketplaceDiscoveryState state;
  final CartController? cart;
  final VoidCallback onRetry;
  final ValueChanged<MarketplaceExpansion> onExpansionSelected;
  final ValueChanged<MarketplaceCardPreview> onCardSelected;
  final void Function(MarketplaceCardPreview card, Color? color)?
      onCardPaletteSelected;

  @override
  State<MarketplaceDiscovery> createState() => _MarketplaceDiscoveryState();
}

class _MarketplaceDiscoveryState extends State<MarketplaceDiscovery> {
  Set<Uri> _initialImages = const {};

  @override
  void initState() {
    super.initState();
    _warmUpInitialImages();
  }

  @override
  void didUpdateWidget(MarketplaceDiscovery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.state.data, oldWidget.state.data)) {
      _warmUpInitialImages();
    }
  }

  void _warmUpInitialImages() {
    final state = widget.state;
    final urls = {
      for (final expansion in state.expansions.take(2))
        marketplaceImageUri(expansion.imageUrl),
      for (final card in state.topSellers.take(2))
        marketplaceImageUri(card.imageUrl),
    }.nonNulls.toSet();
    final newUrls = urls.difference(_initialImages);
    _initialImages = urls;
    if (newUrls.isNotEmpty) {
      unawaited(MarketplaceImageCache.warmUpCachedThumbnails(newUrls));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    if (state.data == null && !state.isLoading && !state.hasError) {
      return Align(
        alignment: Alignment.centerLeft,
        child: FilledButton(
            onPressed: widget.onRetry,
            child: const Text('Carica espansioni e più vendute')),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.data?.fromCache == true) ...[
          Text(state.data!.refreshFailed
              ? 'Contenuti salvati · aggiornamento non riuscito'
              : state.isLoading
                  ? 'Contenuti salvati · aggiornamento in corso'
                  : 'Contenuti salvati'),
          if (!state.isLoading && state.data!.refreshFailed)
            Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                    onPressed: widget.onRetry, child: const Text('Riprova'))),
          const SizedBox(height: 12),
        ],
        Espansioni(
          expansions: state.expansions,
          isLoading: state.expansionsLoading,
          hasError: state.expansionsUnavailable,
          onRetry: widget.onRetry,
          onSelected: widget.onExpansionSelected,
        ),
        const SizedBox(height: 28),
        TopSellers(
          cart: widget.cart,
          cards: state.topSellers,
          isLoading: state.topSellersLoading,
          hasError: state.topSellersUnavailable,
          onRetry: widget.onRetry,
          onSelected: widget.onCardSelected,
          onPaletteSelected: widget.onCardPaletteSelected,
        ),
      ],
    );
  }
}

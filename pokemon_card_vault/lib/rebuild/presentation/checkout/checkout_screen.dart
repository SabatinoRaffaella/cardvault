import 'package:flutter/material.dart';
import '../../controller/cart_controller.dart';
import '../../controller/checkout_controller.dart';
import '../../model/checkout_group.dart';
import '../../style/checkout_style.dart';
import '../shared/component/utility_bar.dart';
import '../shared/price_format.dart';
import 'component/checkout_pile_card.dart';
import 'component/checkout_offer_dialog.dart';
import '../../controller/shipping_addresses_controller.dart';
import 'atomics/delivery_compass_button.dart';
import 'component/checkout_delivery_menu.dart';
import 'component/checkout_payment_bar.dart';
import 'component/checkout_review_dialog.dart';
import '../../service/checkout_shipping_service.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen(
      {super.key,
      required this.cart,
      this.addresses,
      this.shipping,
      this.onDestinationSelected,
      this.navigationIndex = 0});
  final CartController cart;
  final ShippingAddressesController? addresses;
  final CheckoutShippingService? shipping;
  final ValueChanged<int>? onDestinationSelected;
  final int navigationIndex;
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  late CheckoutController _controller;
  String? _activePileId;
  int _switchDirection = 1;
  bool _inspecting = false;
  @override
  void initState() {
    super.initState();
    _controller = CheckoutController(widget.cart,
        addresses: widget.addresses, shipping: widget.shipping);
  }

  @override
  void didUpdateWidget(CheckoutScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cart != widget.cart ||
        oldWidget.addresses != widget.addresses ||
        oldWidget.shipping != widget.shipping) {
      _controller.dispose();
      _controller = CheckoutController(widget.cart,
          addresses: widget.addresses, shipping: widget.shipping);
      _activePileId = null;
      _inspecting = false;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _switchBundle(int direction) {
    final piles = _controller.piles;
    if (piles.isEmpty) return;
    final found = piles.indexWhere((pile) => pile.id == _activePileId);
    final index = found < 0 ? 0 : found;
    final next = index + direction;
    if (next < 0 || next >= piles.length) return;
    setState(() {
      _activePileId = piles[next].id;
      _switchDirection = direction;
    });
  }

  void _removeCopy(String id) {
    if (!_controller.removeCopy(id) || !mounted) return;
    final name = _controller.removedItem?.card.name ?? 'card';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text('Removed one copy of $name'),
          duration: const Duration(seconds: 8),
          action: SnackBarAction(label: 'Undo', onPressed: _undo)));
  }

  void _undo() {
    if (!mounted) return;
    final removed = _controller.removedItem;
    final restored = _controller.undoRemoval();
    if (restored && removed != null) {
      for (final pile in _controller.piles) {
        if (pile.groups.any((group) =>
            group.offers.any((row) => row.listing.id == removed.listing.id))) {
          setState(() => _activePileId = pile.id);
          break;
        }
      }
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (!restored) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('This removal can no longer be undone.')));
    }
  }

  void _openGroup(CheckoutPile pile, CheckoutGroupKey key) {
    _controller.selectPileGroup(pile, key);
    showDialog<void>(
        context: context,
        builder: (_) => CheckoutOfferDialog(
            controller: _controller,
            pileId: pile.id,
            onRemoveCopy: _removeCopy,
            onUndo: _undo));
  }

  Future<void> _showDelivery() async {
    final review = await showCheckoutDeliveryMenu(context, _controller);
    if (mounted && review == true && _controller.canReview) _showReview();
  }

  void _showReview() {
    _controller.refreshShippingIfStale();
    if (!_controller.canReview) return;
    showDialog<void>(
        context: context,
        builder: (_) => CheckoutReviewDialog(controller: _controller));
  }

  @override
  Widget build(BuildContext context) => Theme(
      data: CheckoutStyle.theme(Theme.of(context)),
      child: Builder(builder: _buildPage));

  Widget _buildPage(BuildContext context) => ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final cart = widget.cart;
        final groups = _controller.groups;
        final piles = _controller.piles;
        final index = piles.indexWhere((pile) => pile.id == _activePileId);
        final activeIndex = index < 0 ? 0 : index;
        return Scaffold(
          appBar: AppBar(title: const Text('Checkout'), actions: [
            if (_controller.canUndo)
              IconButton(
                  tooltip: 'Undo last removal',
                  onPressed: _undo,
                  icon: const Icon(Icons.undo)),
            DeliveryCompassButton(
                selected: _controller.deliveryAddress != null,
                onPressed: _showDelivery),
            const SizedBox(width: 8),
          ]),
          body: ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: SafeArea(
                  top: false,
                  child: ListView(
                    padding: CheckoutStyle.pagePadding,
                    children: [
                      Text('Cart',
                          style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 8),
                      Text(
                          '${groups.fold<int>(0, (n, g) => n + g.quantity)} cards · ${groups.length} groups'),
                      if (cart.isLoading)
                        const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: LinearProgressIndicator()),
                      if (cart.error != null) ...[
                        Text(cart.error!),
                        Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                                onPressed: cart.retry,
                                child: const Text('Retry cart'))),
                      ],
                      if (groups.isEmpty && !cart.isLoading && cart.canEdit)
                        const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Text('Your cart is empty.')),
                      if (groups.isNotEmpty) ...[
                        Wrap(spacing: 12, children: [
                          TextButton(
                              onPressed: cart.canEdit
                                  ? () => _controller.selectAll(true)
                                  : null,
                              child: const Text('Select all')),
                          TextButton(
                              onPressed: cart.canEdit
                                  ? () => _controller.selectAll(false)
                                  : null,
                              child: const Text('Deselect all')),
                        ]),
                        Row(children: [
                          IconButton(
                              tooltip: 'Previous bundle',
                              onPressed: activeIndex > 0
                                  ? () => _switchBundle(-1)
                                  : null,
                              icon: const Icon(Icons.chevron_left)),
                          Expanded(
                              child: Text(
                                  'Bundle ${activeIndex + 1} of ${piles.length}',
                                  textAlign: TextAlign.center)),
                          IconButton(
                              tooltip: 'Next bundle',
                              onPressed: activeIndex < piles.length - 1
                                  ? () => _switchBundle(1)
                                  : null,
                              icon: const Icon(Icons.chevron_right)),
                        ]),
                        AnimatedSwitcher(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 200),
                            transitionBuilder: (child, animation) =>
                                SlideTransition(
                                    position: Tween<Offset>(
                                            begin: Offset(
                                                .10 * _switchDirection, 0),
                                            end: Offset.zero)
                                        .animate(animation),
                                    child: FadeTransition(
                                        opacity: animation, child: child)),
                            child: CheckoutPileCard(
                                key: ValueKey(piles[activeIndex].id),
                                pile: piles[activeIndex],
                                controller: _controller,
                                inspecting: _inspecting,
                                onInspectionChanged: (value) =>
                                    setState(() => _inspecting = value),
                                onOpenGroup: (key) =>
                                    _openGroup(piles[activeIndex], key),
                                onRemoveCopy: _removeCopy,
                                onNext: activeIndex < piles.length - 1
                                    ? () => _switchBundle(1)
                                    : null,
                                onPrevious: activeIndex > 0
                                    ? () => _switchBundle(-1)
                                    : null)),
                        const SizedBox(height: 20),
                        OutlinedButton.icon(
                            onPressed: _showDelivery,
                            icon: const Icon(Icons.local_shipping_outlined),
                            label: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text('Delivery & payment'),
                                      Text(
                                          '${_controller.deliveryAddress?.city ?? 'Choose address'} · '
                                          '${_controller.selectedShipping?.label ?? 'Choose shipping'} · '
                                          '${_controller.paymentMethod == null ? 'Choose payment' : 'Card'}'),
                                    ]))),
                        const SizedBox(height: 8),
                        Text(
                            '${_controller.selectedCount} copies selected · '
                            'Items ${_controller.itemsEuroCents == null ? '—' : euroPrice(_controller.itemsEuroCents!)}',
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ],
                  ))),
          bottomNavigationBar:
              Column(mainAxisSize: MainAxisSize.min, children: [
            if (groups.isNotEmpty)
              SafeArea(
                  top: false,
                  bottom: widget.onDestinationSelected == null,
                  child: CheckoutPaymentBar(
                      controller: _controller, onReview: _showReview)),
            if (widget.onDestinationSelected != null)
              UtilityBar(
                  selectedIndex: widget.navigationIndex,
                  onDestinationSelected: widget.onDestinationSelected!),
          ]),
        );
      });
}

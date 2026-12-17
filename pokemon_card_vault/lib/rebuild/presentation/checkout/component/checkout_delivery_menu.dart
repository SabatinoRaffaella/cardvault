import 'package:flutter/material.dart';
import '../../../controller/checkout_controller.dart';
import '../../../model/checkout_shipping.dart';
import '../../../style/checkout_style.dart';
import '../../shared/price_format.dart';
import '../atomics/checkout_option_section.dart';
import 'checkout_address_options.dart';
import 'checkout_shipping_methods.dart';
import 'checkout_totals.dart';
import 'checkout_payment_bar.dart';

Future<bool?> showCheckoutDeliveryMenu(
    BuildContext context, CheckoutController controller) async {
  final book = controller.addresses;
  controller.refreshShippingIfStale();
  if (book != null && book.authenticated && !book.loaded) book.load();
  return showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor:
          CheckoutStyle.theme(Theme.of(context)).colorScheme.surface,
      builder: (_) => Theme(
          data: CheckoutStyle.theme(Theme.of(context)),
          child: _DeliveryMenu(controller: controller)));
}

class _DeliveryMenu extends StatefulWidget {
  const _DeliveryMenu({required this.controller});
  final CheckoutController controller;
  @override
  State<_DeliveryMenu> createState() => _DeliveryMenuState();
}

class _DeliveryMenuState extends State<_DeliveryMenu> {
  int? _scope;
  late bool _addressOpen = widget.controller.deliveryAddress == null;
  bool _shippingOpen = true, _paymentOpen = false;
  @override
  Widget build(BuildContext context) => SafeArea(
      top: false,
      child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .85,
          child: ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) {
                final controller = widget.controller,
                    book = controller.addresses;
                if (book != null && _scope != book.scopeRevision) {
                  if (_scope != null) {
                    _addressOpen = true;
                    _shippingOpen = true;
                    _paymentOpen = false;
                  }
                  _scope = book.scopeRevision;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted &&
                        book.authenticated &&
                        !book.loading &&
                        !book.loaded) {
                      book.load();
                    }
                  });
                }
                final address = controller.deliveryAddress;
                final shipping = controller.selectedShipping;
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(children: [
                            Expanded(
                                child: Text('Delivery & payment',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium)),
                            IconButton(
                                tooltip: 'Close checkout options',
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(Icons.close)),
                          ])),
                      Flexible(
                          child: ListView(
                              padding: const EdgeInsets.all(16),
                              children: [
                            CheckoutOptionSection(
                                title: 'Delivery address',
                                summary: address == null
                                    ? 'Choose an address'
                                    : '${address.label.isEmpty ? address.fullName : address.label} · ${address.city} · ${address.countryCode}',
                                icon: Icons.location_on_outlined,
                                expanded: _addressOpen,
                                onToggle: () => setState(
                                    () => _addressOpen = !_addressOpen),
                                child: CheckoutAddressOptions(
                                    controller: controller,
                                    onChosen: () => setState(() {
                                          _addressOpen = false;
                                          _shippingOpen = true;
                                        }))),
                            CheckoutOptionSection(
                                title: 'Shipping method',
                                summary: controller.shippingLoading
                                    ? 'Loading shipping options…'
                                    : shipping == null
                                        ? 'Choose shipping'
                                        : '${shipping.label} · ${euroPrice(shipping.amountCents)}',
                                icon: Icons.local_shipping_outlined,
                                expanded: _shippingOpen,
                                onToggle: () => setState(
                                    () => _shippingOpen = !_shippingOpen),
                                child: CheckoutShippingMethods(
                                    controller: controller,
                                    onChosen: () => setState(() {
                                          _shippingOpen = false;
                                          _paymentOpen = true;
                                        }))),
                            CheckoutOptionSection(
                                title: 'Payment method',
                                summary: controller.paymentMethod == null
                                    ? 'Choose payment'
                                    : 'Card (Stripe) · available soon',
                                icon: Icons.credit_card_outlined,
                                expanded: _paymentOpen,
                                onToggle: () => setState(
                                    () => _paymentOpen = !_paymentOpen),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      RadioGroup<CheckoutPaymentMethod>(
                                          groupValue: controller.paymentMethod,
                                          onChanged: (method) {
                                            if (method != null) {
                                              controller.selectPayment(method);
                                              setState(
                                                  () => _paymentOpen = false);
                                            }
                                          },
                                          child: const RadioListTile<
                                                  CheckoutPaymentMethod>(
                                              value: CheckoutPaymentMethod.card,
                                              contentPadding: EdgeInsets.zero,
                                              title: Text('Card (Stripe)'),
                                              subtitle: Text(
                                                  'Card payment will be available soon.'))),
                                      const ListTile(
                                          enabled: false,
                                          contentPadding: EdgeInsets.zero,
                                          leading:
                                              Icon(Icons.pause_circle_outline),
                                          title: Text('PKN'),
                                          subtitle: Text('Currently paused')),
                                    ])),
                            Text(controller.reviewBlocker,
                                style: Theme.of(context).textTheme.bodySmall),
                            const SizedBox(height: 8),
                            CheckoutTotals(controller: controller),
                          ])),
                      CheckoutPaymentBar(
                          controller: controller,
                          onReview: () => Navigator.pop(context, true)),
                    ]);
              })));
}

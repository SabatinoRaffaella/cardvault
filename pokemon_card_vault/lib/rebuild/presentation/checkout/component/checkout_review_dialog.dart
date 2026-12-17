import 'package:flutter/material.dart';
import '../../../controller/checkout_controller.dart';
import '../../../service/checkout_shipping_service.dart';
import '../../../style/checkout_style.dart';
import '../../shared/price_format.dart';
import 'checkout_totals.dart';

class CheckoutReviewDialog extends StatelessWidget {
  const CheckoutReviewDialog({super.key, required this.controller});
  final CheckoutController controller;
  String _amount(int? cents) => cents == null ? '—' : euroPrice(cents);
  @override
  Widget build(BuildContext context) => Theme(
      data: CheckoutStyle.theme(Theme.of(context)),
      child: Builder(
          builder: (context) => Dialog(
              insetPadding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxWidth: 480,
                      maxHeight: MediaQuery.sizeOf(context).height * .85),
                  child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: ListenableBuilder(
                          listenable: controller,
                          builder: (context, _) => Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(children: [
                                      Expanded(
                                          child: Text('Review payment',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium)),
                                      IconButton(
                                          tooltip: 'Close review',
                                          onPressed: () =>
                                              Navigator.pop(context),
                                          icon: const Icon(Icons.close)),
                                    ]),
                                    Flexible(
                                        child: SingleChildScrollView(
                                            child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                children: [
                                          if (!controller.canReview)
                                            Text(controller.reviewBlocker),
                                          for (final item
                                              in controller.selectedItems)
                                            ListTile(
                                                contentPadding: EdgeInsets.zero,
                                                title: Text(
                                                    '${item.quantity} × ${item.card.name}'),
                                                subtitle: Text(
                                                    '${item.listing.sellerName} · ${item.listing.condition} · '
                                                    '${item.listing.language}\n${_amount(CheckoutShippingService.itemsEuroCents([
                                                      item
                                                    ]))}')),
                                          const Divider(),
                                          if (controller.deliveryAddress
                                              case final address?)
                                            Text(
                                                '${address.fullName}\n${address.addressLine1}\n'
                                                '${address.addressLine2.isEmpty ? '' : '${address.addressLine2}\n'}'
                                                '${address.postalCode} ${address.city} · ${address.countryCode}'),
                                          const SizedBox(height: 12),
                                          Text(
                                              'Shipping: ${controller.selectedShipping?.label ?? 'Not selected'}'),
                                          Text(
                                              'Payment: ${controller.paymentMethod == null ? 'Not selected' : 'Card (Stripe)'}'),
                                          const SizedBox(height: 12),
                                          CheckoutTotals(
                                              controller: controller),
                                          const SizedBox(height: 12),
                                          const Text(
                                              'Payment is not available yet. No order has been placed.'),
                                        ]))),
                                    const SizedBox(height: 12),
                                    const FilledButton(
                                        onPressed: null,
                                        child: Text('Confirm payment')),
                                  ])))))));
}

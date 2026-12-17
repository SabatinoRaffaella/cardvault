import 'package:flutter/material.dart';
import '../../../controller/checkout_controller.dart';
import '../../shared/price_format.dart';

class CheckoutTotals extends StatelessWidget {
  const CheckoutTotals({super.key, required this.controller});
  final CheckoutController controller;
  @override
  Widget build(BuildContext context) {
    Widget line(String label, int? cents, {bool total = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          Flexible(
              child: Text(cents == null ? '—' : euroPrice(cents),
                  textAlign: TextAlign.end,
                  style:
                      total ? Theme.of(context).textTheme.titleLarge : null)),
        ]));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      line('Items (${controller.selectedCount})', controller.itemsEuroCents),
      line('Shipping', controller.selectedShipping?.amountCents),
      const Divider(),
      line('Estimated total', controller.totalEuroCents, total: true),
      const SizedBox(height: 4),
      Text('Preview conversion: 200 PKN = €1. Shipping estimated by Pokoin.',
          style: Theme.of(context).textTheme.bodySmall),
    ]);
  }
}

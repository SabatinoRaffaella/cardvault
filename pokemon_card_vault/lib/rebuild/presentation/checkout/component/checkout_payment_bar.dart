import 'package:flutter/material.dart';
import '../../../controller/checkout_controller.dart';
import '../../shared/price_format.dart';

/// Always within reach; review is local and never finalizes a payment.
class CheckoutPaymentBar extends StatelessWidget {
  const CheckoutPaymentBar(
      {super.key, required this.controller, required this.onReview});
  final CheckoutController controller;
  final VoidCallback onReview;
  @override
  Widget build(BuildContext context) => Material(
      elevation: 8,
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: LayoutBuilder(builder: (context, constraints) {
            final total =
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Total · EUR', style: Theme.of(context).textTheme.bodySmall),
              Text(
                  controller.totalEuroCents == null
                      ? '—'
                      : euroPrice(controller.totalEuroCents!),
                  style: Theme.of(context).textTheme.titleLarge),
            ]);
            final button = Semantics(
                label: controller.reviewBlocker,
                child: FilledButton.icon(
                    onPressed: controller.canReview ? onReview : null,
                    icon: const Icon(Icons.receipt_long_outlined, size: 20),
                    label: const Text('Review payment')));
            return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (constraints.maxWidth < 340 ||
                      MediaQuery.textScalerOf(context).scale(14) > 20) ...[
                    total,
                    const SizedBox(height: 8),
                    button
                  ] else
                    Row(children: [
                      Expanded(child: total),
                      const SizedBox(width: 12),
                      button
                    ]),
                ]);
          })));
}

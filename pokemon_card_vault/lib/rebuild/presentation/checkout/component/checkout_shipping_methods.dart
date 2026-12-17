import 'package:flutter/material.dart';
import '../../../controller/checkout_controller.dart';
import '../../shared/price_format.dart';

class CheckoutShippingMethods extends StatelessWidget {
  const CheckoutShippingMethods(
      {super.key, required this.controller, required this.onChosen});
  final CheckoutController controller;
  final VoidCallback onChosen;
  @override
  Widget build(BuildContext context) {
    final choices = controller.shippingChoices;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (controller.shippingLoading) const LinearProgressIndicator(),
      if (controller.deliveryAddress == null)
        const Text('Choose a delivery address first.')
      else if (controller.selectedCount == 0)
        const Text('Select cards to see shipping options.')
      else if (!controller.shippingLoading && choices.isEmpty) ...[
        const Text(
            'Shipping options are unavailable. Check the route and seller details, or try again.'),
        TextButton.icon(
            onPressed: controller.retryShipping,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry shipping')),
      ],
      if (choices.isNotEmpty)
        RadioGroup<String>(
            groupValue: controller.selectedShipping?.id,
            onChanged: (id) {
              if (id != null) {
                controller.selectShipping(id);
                onChosen();
              }
            },
            child: Column(children: [
              for (final choice in choices)
                RadioListTile<String>(
                    value: choice.id,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                        '${choice.label} · ${euroPrice(choice.amountCents)}'),
                    subtitle: Text(
                        '${choice.parcels} ${choice.parcels == 1 ? 'parcel' : 'parcels'} · EUR shipping total')),
            ])),
      if (!controller.allowUntracked)
        const Text(
            'Untracked shipping is limited to item totals up to €20.00.'),
      const ListTile(
          enabled: false,
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.pending_outlined),
          title: Text('Pokoin Flex'),
          subtitle: Text('Coming soon')),
      if (controller.selectedShipping case final selected?)
        for (final quote in controller.shippingQuotes)
          Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                  '${quote.parcel.sellerName} · ${quote.parcel.request.fromCountry} → '
                  '${quote.parcel.request.toCountry} · '
                  '${euroPrice(quote.options.firstWhere((option) => option.id == selected.id).amountCents)}',
                  style: Theme.of(context).textTheme.bodySmall)),
    ]);
  }
}

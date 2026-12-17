import 'package:flutter/material.dart';
import '../../../controller/checkout_controller.dart';
import '../../../model/checkout_shipping.dart';
import '../../shared/price_format.dart';

class CheckoutShippingMethods extends StatelessWidget {
  const CheckoutShippingMethods(
      {super.key, required this.controller, required this.onChosen});
  final CheckoutController controller;
  final VoidCallback onChosen;

  String _issueText(CheckoutParcelQuote quote) =>
      switch (quote.issue(allowUntracked: controller.allowUntracked)) {
        CheckoutShippingIssue.missingSeller =>
          'Seller identity is missing from this saved offer. Refresh the offer before continuing.',
        CheckoutShippingIssue.invalidRoute =>
          'The origin or destination country is missing or invalid.',
        CheckoutShippingIssue.requestFailed =>
          'The shipping request failed. Please try again.',
        CheckoutShippingIssue.noRates =>
          'Pokoin returned no shipping rates for this route and card count.',
        CheckoutShippingIssue.noEligibleService =>
          'Only untracked shipping was returned, but the selected item total exceeds €20.00.',
        null => '',
      };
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
        Text(controller.shippingProblems.isEmpty
            ? 'No common shipping method is available for all selected parcels.'
            : 'Shipping cannot be estimated for all selected cards.'),
        for (final quote in controller.shippingProblems)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                        '${quote.parcel.sellerName} · '
                        '${quote.parcel.request.fromCountry.isEmpty ? '?' : quote.parcel.request.fromCountry} → '
                        '${quote.parcel.request.toCountry.isEmpty ? '?' : quote.parcel.request.toCountry}',
                        style: Theme.of(context).textTheme.titleSmall),
                    if (quote.parcel.cardNames.isNotEmpty)
                      Text(quote.parcel.cardNames.join(', ')),
                    Text('${quote.parcel.request.cards} selected '
                        '${quote.parcel.request.cards == 1 ? 'copy' : 'copies'}'),
                    Text(_issueText(quote)),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                        onPressed: () =>
                            controller.excludeShippingParcel(quote.parcel.id),
                        icon: const Icon(Icons.remove_shopping_cart_outlined),
                        label: Text(quote.parcel.request.cards == 1
                            ? 'Exclude this card'
                            : 'Exclude these cards')),
                  ])),
        if (controller.shippingProblems.isNotEmpty)
          const Text(
              'Excluded cards stay in your cart. You can select them again in Checkout.'),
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

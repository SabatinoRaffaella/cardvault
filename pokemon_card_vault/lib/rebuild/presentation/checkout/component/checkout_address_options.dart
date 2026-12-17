import 'package:flutter/material.dart';
import '../../../controller/checkout_controller.dart';
import '../../shared/component/shipping_address_editor.dart';

class CheckoutAddressOptions extends StatelessWidget {
  const CheckoutAddressOptions(
      {super.key, required this.controller, required this.onChosen});
  final CheckoutController controller;
  final VoidCallback onChosen;
  @override
  Widget build(BuildContext context) {
    final book = controller.addresses;
    if (book == null || !book.authenticated) {
      return const Text('Sign in to choose and manage delivery addresses.');
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (book.loading || book.busy) const LinearProgressIndicator(),
      if (book.error != null) ...[
        Text(book.error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error)),
        TextButton(
            onPressed: book.busy || book.loading ? null : book.load,
            child: const Text('Retry addresses')),
      ],
      if (book.loaded && book.items.isEmpty && book.error == null)
        const Text('No saved addresses. Add one below.'),
      RadioGroup<String>(
          groupValue: controller.deliveryAddress?.id,
          onChanged: (id) {
            if (id != null) {
              controller.selectDeliveryAddress(id);
              onChosen();
            }
          },
          child: Column(children: [
            for (final address in book.items)
              Row(children: [
                Expanded(
                    child: RadioListTile<String>(
                        value: address.id,
                        contentPadding: EdgeInsets.zero,
                        enabled: !book.busy &&
                            !book.loading &&
                            book.loaded &&
                            book.error == null,
                        title: Text(address.label.isEmpty
                            ? address.fullName
                            : address.label),
                        subtitle: Text(
                            '${address.fullName}\n${address.addressLine1}\n'
                            '${address.postalCode} ${address.city} · ${address.countryCode}'))),
                IconButton(
                    tooltip: 'Edit address',
                    icon: const Icon(Icons.edit_location_alt_outlined),
                    onPressed: book.busy || book.loading || !book.loaded
                        ? null
                        : () => showShippingAddressEditor(context, book,
                            address: address)),
              ]),
          ])),
      TextButton.icon(
          icon: const Icon(Icons.add_location_alt_outlined),
          label: const Text('Add address / map'),
          onPressed: book.busy || book.loading || !book.loaded
              ? null
              : () => showShippingAddressEditor(context, book)),
    ]);
  }
}

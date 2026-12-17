import 'package:flutter/material.dart';
import '../../constants/seller_country_constants.dart';
import '../shared/component/shipping_address_editor.dart';
import '../../controller/shipping_addresses_controller.dart';
import '../../model/shipping_address.dart';

class ShippingAddressesScreen extends StatefulWidget {
  const ShippingAddressesScreen({super.key, required this.controller});
  final ShippingAddressesController controller;
  @override
  State<ShippingAddressesScreen> createState() =>
      _ShippingAddressesScreenState();
}

class _ShippingAddressesScreenState extends State<ShippingAddressesScreen> {
  int? _loadedScope;
  @override
  void initState() {
    super.initState();
    _loadedScope = widget.controller.scopeRevision;
    widget.controller.load();
  }

  void _edit([ShippingAddress? address]) =>
      showShippingAddressEditor(context, widget.controller, address: address);
  Future<void> _remove(ShippingAddress address) async {
    final scope = widget.controller.scopeRevision;
    final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Rimuovere questo indirizzo?'),
                content: const Text(
                    'Non sarà più disponibile tra gli indirizzi del tuo account.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Annulla')),
                  TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Rimuovi'))
                ]));
    if (accepted == true &&
        mounted &&
        scope == widget.controller.scopeRevision) {
      await widget.controller.remove(address.id);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Indirizzi di spedizione')),
      body: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final c = widget.controller;
            if (c.authenticated && _loadedScope != c.scopeRevision) {
              final scope = c.scopeRevision;
              _loadedScope = scope;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && scope == c.scopeRevision) c.load();
              });
            }
            if (!c.authenticated) {
              return const Center(
                  child: Text('Accedi per gestire i tuoi indirizzi.'));
            }
            return ListView(padding: const EdgeInsets.all(20), children: [
              const Text(
                  'L’indirizzo predefinito fornisce il Paese iniziale per i nuovi listing. Il Paese nel modulo di vendita resta modificabile.'),
              const SizedBox(height: 16),
              if (c.loading || c.busy) const LinearProgressIndicator(),
              if (c.error != null) ...[
                Text(c.error!),
                TextButton(
                    onPressed: c.busy || c.loading ? null : c.load,
                    child: const Text('Ricarica indirizzi'))
              ],
              if (c.loaded && c.items.isEmpty)
                const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text('Non hai ancora salvato indirizzi.')),
              for (final address in c.items)
                Card(
                    child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                  address.label.isEmpty
                                      ? address.fullName
                                      : address.label,
                                  style:
                                      Theme.of(context).textTheme.titleMedium),
                              if (address.isDefault)
                                const Align(
                                    alignment: Alignment.centerLeft,
                                    child: Chip(
                                        label: Text('Predefinito'),
                                        avatar: Icon(Icons.check, size: 18))),
                              Text([
                                address.fullName,
                                address.addressLine1,
                                address.addressLine2,
                                '${address.postalCode} ${address.city}',
                                sellerCountryNames[address.countryCode] ??
                                    address.countryCode,
                                address.phoneNumber
                              ].where((s) => s.trim().isNotEmpty).join('\n')),
                              const SizedBox(height: 8),
                              Wrap(spacing: 8, children: [
                                if (!address.isDefault)
                                  TextButton(
                                      onPressed: c.busy || !c.loaded
                                          ? null
                                          : () => c.setDefault(address),
                                      child: const Text('Rendi predefinito')),
                                TextButton(
                                    onPressed: c.busy || !c.loaded
                                        ? null
                                        : () => _edit(address),
                                    child: const Text('Modifica')),
                                TextButton(
                                    onPressed: c.busy || !c.loaded
                                        ? null
                                        : () => _remove(address),
                                    child: const Text('Rimuovi')),
                              ]),
                            ]))),
              const SizedBox(height: 12),
              FilledButton.icon(
                  onPressed:
                      c.busy || c.loading || !c.loaded ? null : () => _edit(),
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: const Text('Aggiungi indirizzo')),
            ]);
          }));
}

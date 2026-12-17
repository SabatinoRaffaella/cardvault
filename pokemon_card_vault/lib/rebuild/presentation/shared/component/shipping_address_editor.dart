import 'package:flutter/material.dart';
import '../../../constants/seller_country_constants.dart';
import '../../../controller/shipping_addresses_controller.dart';
import '../../../controller/shipping_map_controller.dart';
import '../../../model/shipping_address.dart';
import '../../../style/shipping_address_style.dart';
import 'shipping_address_map.dart';

Future<void> showShippingAddressEditor(
        BuildContext context, ShippingAddressesController controller,
        {ShippingAddress? address}) =>
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _AddressEditor(
            controller: controller,
            address: address ??
                ShippingAddress(isDefault: controller.items.isEmpty)));

class _AddressEditor extends StatefulWidget {
  const _AddressEditor({required this.controller, required this.address});
  final ShippingAddressesController controller;
  final ShippingAddress address;
  @override
  State<_AddressEditor> createState() => _AddressEditorState();
}

class _AddressEditorState extends State<_AddressEditor> {
  final _form = GlobalKey<FormState>();
  final _map = ShippingMapController();
  @override
  void initState() {
    super.initState();
    _map.initialize();
  }

  ShippingAddress _draft() => ShippingAddress.fromJson({
        for (final e in _fields.entries) e.key: e.value.text,
        'id': widget.address.id,
        'countryCode': _country,
        'isDefault': _default,
      });
  void _applyMap(ShippingAddress suggestion) {
    if (widget.controller.busy || _scope != widget.controller.scopeRevision) {
      return;
    }
    final address = ShippingMapController.applySuggestion(_draft(), suggestion);
    for (final key in ['addressLine1', 'postalCode', 'city']) {
      _fields[key]!.text = address.toJson()[key] as String;
    }
    if (sellerShipFromCountries.containsKey(address.countryCode)) {
      setState(() => _country = address.countryCode);
    }
  }

  late final int _scope = widget.controller.scopeRevision;
  late final _fields = {
    for (final e in widget.address.toJson().entries)
      if (e.value is String)
        e.key: TextEditingController(text: e.value as String)
  };
  late String _country =
      sellerShipFromCountries.containsKey(widget.address.countryCode)
          ? widget.address.countryCode
          : '';
  late bool _default = widget.address.isDefault;
  @override
  void dispose() {
    _map.dispose();
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate() ||
        _scope != widget.controller.scopeRevision) {
      return;
    }
    final address = ShippingAddress.fromJson({
      for (final e in _fields.entries) e.key: e.value.text,
      'id': widget.address.id,
      'countryCode': _country,
      'isDefault': _default
    });
    if (await widget.controller.save(address) && mounted) {
      Navigator.of(context).pop();
    }
  }

  Widget _field(String key, String label,
          {String? hint,
          TextInputType? keyboardType,
          TextCapitalization capitalization = TextCapitalization.none}) =>
      TextFormField(
        key: ValueKey(key),
        controller: _fields[key],
        enabled: !widget.controller.busy,
        maxLength: key == 'label' ? 60 : 160,
        keyboardType: keyboardType,
        textCapitalization: capitalization,
        textInputAction: TextInputAction.next,
        decoration: ShippingAddressStyle.field(label, hint: hint),
        validator: (value) => const [
                  'fullName',
                  'addressLine1',
                  'postalCode',
                  'city'
                ].contains(key) &&
                (value ?? '').trim().isEmpty
            ? 'Campo obbligatorio'
            : null,
      );

  Widget _section(String title, IconData icon) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 12),
      child: Row(children: [
        Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleSmall)),
      ]));

  Widget _row(Widget first, Widget second,
          {int firstFlex = 1, int secondFlex = 1}) =>
      LayoutBuilder(builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        if (constraints.maxWidth <
            ShippingAddressStyle.pairMinWidth * textScale) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                first,
                const SizedBox(height: ShippingAddressStyle.fieldGap),
                second,
              ]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: firstFlex, child: first),
          const SizedBox(width: ShippingAddressStyle.fieldGap),
          Expanded(flex: secondFlex, child: second),
        ]);
      });

  Widget _countryField() => DropdownButtonFormField<String>(
      key: ValueKey(_country),
      initialValue: _country,
      isExpanded: true,
      decoration: ShippingAddressStyle.field('Paese'),
      items: sellerShipFromCountries.entries
          .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
          .toList(),
      validator: (value) =>
          value == null || value.isEmpty ? 'Seleziona il Paese' : null,
      onChanged: widget.controller.busy
          ? null
          : (value) => setState(() => _country = value ?? ''));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        if (_scope != widget.controller.scopeRevision ||
            !widget.controller.authenticated) {
          return const SafeArea(
              child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                      'Account cambiato. Riapri gli indirizzi dal Profilo.')));
        }
        return SafeArea(
            child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                    20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 24),
                child: Form(
                    key: _form,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                              widget.address.id.isEmpty
                                  ? 'Nuovo indirizzo'
                                  : 'Modifica indirizzo',
                              style: Theme.of(context).textTheme.titleLarge),
                          _section('Dati personali', Icons.person_outline),
                          _row(
                              _field('fullName', 'Nome e cognome',
                                  capitalization: TextCapitalization.words),
                              _field('phoneNumber', 'Telefono',
                                  hint: 'Facoltativo',
                                  keyboardType: TextInputType.phone),
                              firstFlex: 3,
                              secondFlex: 2),
                          _section('Indirizzo di spedizione',
                              Icons.local_shipping_outlined),
                          _row(
                              _field('addressLine1', 'Indirizzo',
                                  capitalization: TextCapitalization.words,
                                  keyboardType: TextInputType.streetAddress),
                              _field('postalCode', 'CAP'),
                              firstFlex: 3),
                          const SizedBox(height: ShippingAddressStyle.fieldGap),
                          _row(
                              _field('city', 'Città',
                                  capitalization: TextCapitalization.words),
                              _countryField()),
                          const SizedBox(height: 4),
                          ExpansionTile(
                              dense: true,
                              tilePadding: EdgeInsets.zero,
                              childrenPadding:
                                  const EdgeInsets.only(bottom: 12),
                              maintainState: true,
                              title: const Text('Dettagli facoltativi'),
                              children: [
                                _row(
                                    _field('label', 'Etichetta',
                                        hint: 'Es. Casa'),
                                    _field('addressLine2',
                                        'Interno / seconda riga'))
                              ]),
                          ShippingAddressMap(
                              controller: _map,
                              address: _draft,
                              onApply: _applyMap,
                              enabled: !widget.controller.busy),
                          CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Indirizzo predefinito'),
                              value: _default,
                              onChanged: widget.controller.busy
                                  ? null
                                  : (value) => setState(
                                      () => _default = value ?? false)),
                          if (widget.controller.error != null)
                            Text(widget.controller.error!),
                          FilledButton(
                              onPressed: widget.controller.busy ||
                                      !widget.controller.loaded
                                  ? null
                                  : _save,
                              child: Text(widget.controller.busy
                                  ? 'Salvataggio…'
                                  : 'Salva indirizzo')),
                        ]))));
      });
}

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../controller/shipping_map_controller.dart';
import '../../../model/shipping_address.dart';
import '../../../model/shipping_map_location.dart';

class ShippingAddressMap extends StatefulWidget {
  const ShippingAddressMap(
      {super.key,
      required this.controller,
      required this.address,
      required this.onApply,
      this.enabled = true});
  final ShippingMapController controller;
  final ShippingAddress Function() address;
  final ValueChanged<ShippingAddress> onApply;
  final bool enabled;
  @override
  State<ShippingAddressMap> createState() => _ShippingAddressMapState();
}

class _ShippingAddressMapState extends State<ShippingAddressMap> {
  GoogleMapController? _map;
  ShippingMapLocation? _shown;
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_syncCamera);
  }

  void _syncCamera() {
    final point = widget.controller.point;
    if (_map == null || point == null || identical(point, _shown)) return;
    _shown = point;
    _map!.animateCamera(CameraUpdate.newLatLngZoom(
        LatLng(point.latitude, point.longitude), 16));
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncCamera);
    _map = null; // GoogleMap owns disposal of its native controller.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final point = c.point;
        final enabled = widget.enabled && !c.busy;
        return Card(
            child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Indirizzo sulla mappa'),
                      const SizedBox(height: 8),
                      if (c.checking)
                        const LinearProgressIndicator()
                      else if (c.configured) ...[
                        SizedBox(
                            height: 210,
                            child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: GoogleMap(
                                    initialCameraPosition: const CameraPosition(
                                        target: LatLng(42, 12), zoom: 5),
                                    onMapCreated: (map) {
                                      _map = map;
                                      _syncCamera();
                                    },
                                    myLocationButtonEnabled: false,
                                    mapToolbarEnabled: false,
                                    zoomControlsEnabled: false,
                                    gestureRecognizers: {
                                      Factory<OneSequenceGestureRecognizer>(
                                          () => EagerGestureRecognizer())
                                    },
                                    onTap: enabled
                                        ? (p) => c.choosePoint(
                                            ShippingMapLocation(
                                                p.latitude, p.longitude))
                                        : null,
                                    markers: {
                                      if (point != null)
                                        Marker(
                                            markerId:
                                                const MarkerId('delivery'),
                                            position: LatLng(point.latitude,
                                                point.longitude),
                                            draggable: enabled,
                                            onDragEnd: (p) => c.choosePoint(
                                                ShippingMapLocation(
                                                    p.latitude, p.longitude)))
                                    }))),
                        const SizedBox(height: 8),
                        const Text(
                            'Tocca la mappa o sposta il segnaposto. Controlla il suggerimento prima di usarlo: i campi restano modificabili.'),
                        OutlinedButton.icon(
                            onPressed: enabled
                                ? () => c.showAddress(widget.address())
                                : null,
                            icon: const Icon(Icons.search),
                            label: const Text('Mostra indirizzo sulla mappa')),
                        if (c.suggestion case final suggestion?) ...[
                          Text([
                            suggestion.addressLine1,
                            '${suggestion.postalCode} ${suggestion.city}',
                            suggestion.countryCode
                          ].where((s) => s.trim().isNotEmpty).join(', ')),
                          TextButton.icon(
                              onPressed: enabled
                                  ? () => widget.onApply(suggestion)
                                  : null,
                              icon: const Icon(Icons.place_outlined),
                              label: const Text('Usa questo punto')),
                        ],
                      ] else ...[
                        const Icon(Icons.map_outlined, size: 36),
                        const Text(
                            'Puoi verificare l’indirizzo su Google Maps e continuare a modificare i campi qui. La mappa interna non è ancora attiva.'),
                      ],
                      if (c.busy) const LinearProgressIndicator(),
                      if (c.error != null)
                        Text(c.error!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error)),
                      TextButton.icon(
                          onPressed: widget.enabled
                              ? () => c.openAddress(widget.address())
                              : null,
                          icon: const Icon(Icons.open_in_new),
                          label: const Text('Apri Google Maps')),
                    ])));
      });
}

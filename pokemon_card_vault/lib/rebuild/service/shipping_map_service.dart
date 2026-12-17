import '../model/shipping_address.dart';
import '../model/shipping_map_location.dart';
import '../provider/shipping_map_provider.dart';

class ShippingMapService {
  ShippingMapService({ShippingMapProvider? provider})
      : _provider = provider ?? ShippingMapProvider();
  final ShippingMapProvider _provider;
  Future<bool> configured() => _provider.configured();

  // Only postal fields go to Maps; never recipient, phone or internal notes.
  static String query(ShippingAddress address) => [
        address.addressLine1,
        address.postalCode,
        address.city,
        address.countryCode
      ].map((s) => s.trim()).where((s) => s.isNotEmpty).join(', ');
  static Uri mapsUri(ShippingAddress address) => Uri.https(
      'www.google.com', '/maps/search/', {'api': '1', 'query': query(address)});

  Future<ShippingMapLocation?> locate(ShippingAddress address) =>
      _provider.locate(query(address));
  Future<ShippingMapLocation?> reverse(ShippingMapLocation point) =>
      _provider.reverse(point);
  Future<bool> open(ShippingAddress address) =>
      _provider.open(mapsUri(address));
}

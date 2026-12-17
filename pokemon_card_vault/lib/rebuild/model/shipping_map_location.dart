import 'shipping_address.dart';

/// A temporary map result, never part of the account-address API payload.
class ShippingMapLocation {
  const ShippingMapLocation(this.latitude, this.longitude, {this.address});
  final double latitude, longitude;
  final ShippingAddress? address;
}

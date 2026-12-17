import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../model/shipping_address.dart';
import '../model/shipping_map_location.dart';

class ShippingMapProvider {
  static const _channel = MethodChannel('pokoin.delivery/maps');

  Future<bool> configured() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('configured') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<ShippingMapLocation?> locate(String query) =>
      _lookup('locate', {'query': query});
  Future<ShippingMapLocation?> reverse(ShippingMapLocation point) => _lookup(
      'reverse', {'latitude': point.latitude, 'longitude': point.longitude});

  Future<ShippingMapLocation?> _lookup(
      String method, Map<String, Object> args) async {
    final data = await _channel.invokeMapMethod<String, dynamic>(method, args);
    if (data == null) return null;
    return ShippingMapLocation((data['latitude'] as num).toDouble(),
        (data['longitude'] as num).toDouble(),
        address: ShippingAddress.fromJson(data));
  }

  Future<bool> open(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);
}

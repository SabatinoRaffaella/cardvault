import 'package:flutter/foundation.dart';
import '../model/shipping_address.dart';
import '../model/shipping_map_location.dart';
import '../service/shipping_map_service.dart';

class ShippingMapController extends ChangeNotifier {
  ShippingMapController({ShippingMapService? service})
      : _service = service ?? ShippingMapService();
  final ShippingMapService _service;
  bool configured = false, checking = true, busy = false;
  bool _disposed = false;
  int _revision = 0;
  ShippingMapLocation? point;
  ShippingAddress? suggestion;
  String? error;

  Future<void> initialize() async {
    final available = await _service.configured();
    if (_disposed) return;
    configured = available;
    checking = false;
    notifyListeners();
  }

  Future<void> showAddress(ShippingAddress address) =>
      _lookup(() => _service.locate(address));

  Future<void> choosePoint(ShippingMapLocation value) async {
    point = value;
    await _lookup(() => _service.reverse(value));
  }

  Future<void> _lookup(
      Future<ShippingMapLocation?> Function() operation) async {
    if (_disposed) return;
    final revision = ++_revision;
    busy = true;
    error = null;
    suggestion = null;
    notifyListeners();
    try {
      final found = await operation().timeout(const Duration(seconds: 15));
      if (_disposed || revision != _revision) return;
      if (found == null) {
        error = 'Indirizzo non trovato. Puoi compilare i campi a mano.';
      } else {
        point = found;
        suggestion = found.address;
      }
    } catch (_) {
      if (!_disposed && revision == _revision) {
        error = 'Mappa non disponibile. Riprova o modifica i campi a mano.';
      }
    } finally {
      if (!_disposed && revision == _revision) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> openAddress(ShippingAddress address) async {
    try {
      if (await _service.open(address)) return;
    } catch (_) {
      // The form remains available when no external handler is installed.
    }
    if (!_disposed) {
      error = 'Impossibile aprire Google Maps. Puoi modificare i campi a mano.';
      notifyListeners();
    }
  }

  /// Preserve personal fields and accept only non-empty postal suggestions.
  static ShippingAddress applySuggestion(
          ShippingAddress current, ShippingAddress found) =>
      ShippingAddress.fromJson({
        ...current.toJson(),
        'id': current.id,
        if (found.addressLine1.trim().isNotEmpty)
          'addressLine1': found.addressLine1,
        if (found.postalCode.trim().isNotEmpty) 'postalCode': found.postalCode,
        if (found.city.trim().isNotEmpty) 'city': found.city,
        if (found.countryCode.trim().isNotEmpty)
          'countryCode': found.countryCode,
      });

  @override
  void dispose() {
    _disposed = true;
    ++_revision;
    super.dispose();
  }
}

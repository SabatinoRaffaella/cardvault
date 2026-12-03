import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../model/shipping_address.dart';

class AddressesSnapshot {
  const AddressesSnapshot({
    this.items = const [],
    this.loading = false,
    this.error,
  });

  final List<ShippingAddress> items;
  final bool loading;
  final String? error;
}

typedef LoadAddressesStream = Stream<AddressesSnapshot> Function({
  required String uid,
  required String token,
});

/// Riceve lo stream dal ponte (oppure uno stream finto per una demo).
/// Tiene l'ultimo stato e avvisa il ListenableBuilder.
class ShippingAddressesAdapter extends ChangeNotifier {
  ShippingAddressesAdapter(this._loadAddresses);

  final LoadAddressesStream _loadAddresses;
  StreamSubscription<AddressesSnapshot>? _subscription;
  AddressesSnapshot _state = const AddressesSnapshot();
  String? _uid;
  int _revision = 0;
  bool _disposed = false;

  AddressesSnapshot get state => _state;

  void setUser(String? uid) {
    if (_disposed || uid == _uid) return;
    _uid = uid;
    _cancelLoad();
    _state = const AddressesSnapshot();
    notifyListeners();
  }

  /// Il chiamante passa il token Firebase dell'utente corrente.
  void load({required String uid, required String token}) {
    if (_disposed || uid != _uid || token.isEmpty) return;
    _cancelLoad();
    final revision = _revision;

    try {
      final subscription = _loadAddresses(uid: uid, token: token).listen(
        (next) {
          if (_disposed || revision != _revision) return;
          _state = AddressesSnapshot(
            items: List.unmodifiable(next.items),
            loading: next.loading,
            error: next.error,
          );
          notifyListeners();
        },
        onError: (Object _) => _reportStreamError(revision),
      );
      if (_disposed || revision != _revision) {
        unawaited(subscription.cancel());
      } else {
        _subscription = subscription;
      }
    } catch (_) {
      _reportStreamError(revision);
    }
  }

  void _reportStreamError(int revision) {
    if (_disposed || revision != _revision) return;
    _state = const AddressesSnapshot(
      error: 'Impossibile recuperare gli indirizzi.',
    );
    notifyListeners();
  }

  void _cancelLoad() {
    _revision++;
    unawaited(_subscription?.cancel());
    _subscription = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelLoad();
    super.dispose();
  }
}

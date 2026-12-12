import '../provider/wishlist_provider.dart';
import 'wishlist_monitor_service.dart';

class WishlistService {
  WishlistService({WishlistProvider? provider})
      : _provider = provider ?? WishlistProvider();
  final WishlistProvider _provider;
  Future<Set<String>> readGuest() => _provider.readGuest();
  Stream<Set<String>> watchUser(String uid) => _provider.watchUser(uid);
  Future<void> setSelected(String? uid, String id, bool selected) async {
    if (uid == null) {
      await _provider.setGuest(id, selected);
    } else {
      await _provider.setUser(uid, id, selected);
    }
    if (!selected) {
      await WishlistMonitorService().forget(uid ?? 'guest', id);
    }
  }
}

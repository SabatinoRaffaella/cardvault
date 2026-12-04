import '../provider/wishlist_provider.dart';

class WishlistService {
  WishlistService({WishlistProvider? provider})
      : _provider = provider ?? WishlistProvider();
  final WishlistProvider _provider;
  Future<Set<String>> readGuest() => _provider.readGuest();
  Stream<Set<String>> watchUser(String uid) => _provider.watchUser(uid);
  Future<void> setSelected(String? uid, String id, bool selected) => uid == null
      ? _provider.setGuest(id, selected)
      : _provider.setUser(uid, id, selected);
}

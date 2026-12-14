import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive_flutter/hive_flutter.dart';

class WishlistProvider {
  WishlistProvider({Future<void> Function()? initialize})
      : _initialize = initialize ?? Hive.initFlutter;
  final Future<void> Function() _initialize;
  Future<Box<String>> _guestBox() async {
    await _initialize();
    const name = 'rebuild_wishlist_guest_v1';
    return Hive.isBoxOpen(name)
        ? Hive.box<String>(name)
        : Hive.openBox<String>(name);
  }

  Future<Set<String>> readGuest() async => (await _guestBox()).values.toSet();
  Future<void> setGuest(String id, bool selected) async {
    final box = await _guestBox();
    if (selected) {
      await box.put(id, id);
    } else {
      await box.delete(id);
    }
    await box.flush();
  }

  DocumentReference<Map<String, dynamic>> _document(String uid) =>
      FirebaseFirestore.instance.collection('user_card_watchlists').doc(uid);
  Future<Set<String>> readUser(String uid) async {
    final doc = await _document(uid)
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 15));
    return (doc.data()?['cardIds'] as List? ?? const [])
        .whereType<String>()
        .toSet();
  }

  Stream<Set<String>> watchUser(String uid) => _document(uid).snapshots().map(
      (doc) => (doc.data()?['cardIds'] as List? ?? const [])
          .whereType<String>()
          .toSet());
  Future<void> setUser(String uid, String id, bool selected) =>
      _document(uid).set({
        'cardIds': selected
            ? FieldValue.arrayUnion([id])
            : FieldValue.arrayRemove([id]),
        'updatedAt': FieldValue.serverTimestamp(),
        'expiresAt':
            Timestamp.fromDate(DateTime.now().add(const Duration(days: 365))),
      }, SetOptions(merge: true));
}

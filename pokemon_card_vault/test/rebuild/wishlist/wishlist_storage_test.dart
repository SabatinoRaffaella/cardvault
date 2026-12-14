import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:pokoin/rebuild/provider/wishlist_provider.dart';

void main() {
  late Directory directory;
  late WishlistProvider provider;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('pokoin-wishlist-unit-');
    Hive.init(directory.path);
    provider = WishlistProvider(initialize: () async {});
  });
  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('insert and read real Hive entries without duplicate cards', () async {
    expect(await provider.readGuest(), isEmpty);
    await provider.setGuest('813462', true);
    await provider.setGuest('813462', true);
    await provider.setGuest('248856', true);
    expect(await provider.readGuest(), {'813462', '248856'});
    expect(Hive.box<String>('rebuild_wishlist_guest_v1').length, 2);
  });
  test('read persists after close/reopen and a new provider instance',
      () async {
    await provider.setGuest('813462', true);
    await Hive.close();
    final reopened = WishlistProvider(initialize: () async {});
    expect(await reopened.readGuest(), {'813462'});
  });
  test('delete only the selected card and persist deletion across reopen',
      () async {
    await provider.setGuest('813462', true);
    await provider.setGuest('248856', true);
    await provider.setGuest('813462', false);
    expect(await provider.readGuest(), {'248856'});
    await Hive.close();
    expect(await provider.readGuest(), {'248856'});
    await provider.setGuest('248856', false);
    await provider.setGuest(
        '813462', false); // deleting an absent entry is safe
    await Hive.close();
    expect(await provider.readGuest(), isEmpty);
  });
}

import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pokoin/rebuild/provider/card_provider.dart';
import 'package:pokoin/rebuild/provider/wishlist_alert_provider.dart';
import 'package:pokoin/rebuild/provider/wishlist_monitor_provider.dart';
import 'package:pokoin/rebuild/service/wishlist_monitor_service.dart';

class MemoryMonitorStore extends WishlistMonitorProvider {
  String saved = '{}';
  @override
  Future<T> update<T>(T Function(Map<String, dynamic>) change) async {
    final state = Map<String, dynamic>.from(jsonDecode(saved) as Map);
    final result = change(state);
    saved = jsonEncode(state);
    return result;
  }

  @override
  Future<Map<String, dynamic>> read() async =>
      Map<String, dynamic>.from(jsonDecode(saved) as Map);
}

class SilentAlerts extends WishlistAlertProvider {
  final cancelled = <int>[];
  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
  }
}

void main() {
  late MemoryMonitorStore store;
  late WishlistMonitorService monitor;
  late SilentAlerts alerts;
  late http.Client client;
  double? price;
  var fail = false;
  setUp(() async {
    price = 100;
    fail = false;
    store = MemoryMonitorStore();
    alerts = SilentAlerts();
    client = MockClient((request) async {
      final id = request.url.queryParameters['cardId']!;
      if (request.url.path == '/api/marketplace-card-page') {
        return http.Response(
            jsonEncode({
              'card': {
                'id': id,
                'name': 'Espeon',
                'imageUrl': 'https://example.com/card.webp'
              }
            }),
            200);
      }
      if (fail) return http.Response('{}', 503);
      Map<String, dynamic> row(
              String suffix, String condition, String language, double value) =>
          {
            'id': '$id-$suffix',
            'cardId': id,
            'condition': condition,
            'language': language,
            'pricePkn': value,
            'quantityAvailable': 1,
            'status': 'active',
          };
      return http.Response(
          jsonEncode({
            'listings': [
              if (price != null) row('match', 'NM', 'EN', price!),
              row('wrong-condition', 'SP', 'EN', 1),
              row('wrong-language', 'NM', 'IT', 2),
            ]
          }),
          200);
    });
    monitor = WishlistMonitorService(
        store: store,
        alerts: alerts,
        cardProvider: () => CardProvider(client: client));
    await monitor.sync('guest', {'813462'});
  });
  tearDown(() => client.close());

  test(
      'baseline is local; only a strictly lower matching offer updates it and notifies',
      () async {
    expect(await monitor.run(force: true), isTrue);
    var snapshot = await store.read();
    expect(
        WishlistMonitorService.entries(snapshot)['813462']['minimum'], 10000);
    expect(WishlistMonitorService.notices(snapshot), isEmpty);
    price = 110;
    await monitor.run(force: true);
    price = 100;
    await monitor.run(force: true);
    snapshot = await store.read();
    expect(
        WishlistMonitorService.entries(snapshot)['813462']['minimum'], 10000);
    expect(WishlistMonitorService.notices(snapshot), isEmpty);
    price = 90;
    await monitor.run(force: true);
    snapshot = await store.read();
    expect(WishlistMonitorService.entries(snapshot)['813462']['minimum'], 9000);
    expect(WishlistMonitorService.notices(snapshot), hasLength(1));
    // Recreate the service from its stored snapshot: restarting must not lose
    // the baseline or notify again for the same price.
    monitor = WishlistMonitorService(
        store: store,
        alerts: alerts,
        cardProvider: () => CardProvider(client: client));
    await monitor.run(force: true);
    price = 95;
    await monitor.run(force: true);
    expect(WishlistMonitorService.notices(await store.read()), hasLength(1));
  });
  test(
      'missing offers and API errors preserve the minimum without false discounts',
      () async {
    await monitor.run(force: true);
    price = null;
    await monitor.run(force: true);
    var row = WishlistMonitorService.entries(await store.read())['813462'];
    expect(row['minimum'], 10000);
    expect(row['current'], isNull);
    fail = true;
    expect(await monitor.run(force: true), isFalse);
    row = WishlistMonitorService.entries(await store.read())['813462'];
    expect(row['minimum'], 10000);
    expect(WishlistMonitorService.notices(await store.read()), isEmpty);
  });
  test(
      'delete removes observations and alerts for that card while retaining other cards',
      () async {
    await monitor.run(force: true);
    price = 90;
    await monitor.run(force: true);
    await monitor.sync('guest', {'813462', '248856'});
    await monitor.forget('guest', '813462');
    final snapshot = await store.read();
    expect(WishlistMonitorService.entries(snapshot).keys, ['248856']);
    expect(WishlistMonitorService.notices(snapshot), isEmpty);
    expect(alerts.cancelled, hasLength(1));
  });
  test(
      'changing the tracked condition starts a new baseline, not a discount against NM',
      () async {
    await monitor.run(force: true);
    await monitor.select('813462', 'SP', 'EN');
    expect(
        WishlistMonitorService.entries(await store.read())['813462']['minimum'],
        isNull);
    await monitor.run(force: true);
    expect(
        WishlistMonitorService.entries(await store.read())['813462']['minimum'],
        100);
    expect(WishlistMonitorService.notices(await store.read()), isEmpty);
  });
}

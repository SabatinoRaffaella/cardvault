import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pokoin/rebuild/cache/artwork_activity.dart';
import 'package:pokoin/rebuild/cache/artwork_queue.dart';
import 'package:pokoin/rebuild/provider/wishlist_monitor_provider.dart';
import 'package:pokoin/rebuild/service/card_service.dart';
import 'package:pokoin/rebuild/service/wishlist_monitor_service.dart';

class _LocalStore extends WishlistMonitorProvider {
  final state = <String, dynamic>{
    'context': 'guest',
    'entries': {
      '24': <String, dynamic>{'id': '24'}
    }
  };

  @override
  Future<T> update<T>(T Function(Map<String, dynamic>) change) async =>
      change(state);
}

void main() {
  test('selected checkout image jumps the queue and shares a pending URL',
      () async {
    final activity = ArtworkActivity();
    final queue = ArtworkQueue<String>(activity, limit: 2);
    final started = <String>[];
    final gates = <String, Completer<String>>{};
    Future<String> enqueue(String key) => queue.request(key, () {
          started.add(key);
          return (gates[key] = Completer<String>()).future;
        });
    final first = enqueue('first');
    final second = enqueue('second');
    final hidden = enqueue('hidden');
    final visible = enqueue('visible');
    final selected = enqueue('selected');
    final cart = activity.watch('visible', ArtworkSurface.cart);
    final checkout =
        activity.watch('selected', ArtworkSurface.checkout, selected: true);
    expect(enqueue('selected'), same(selected));
    expect(started, ['first', 'second']);
    expect(activity.queuedDownloads, 3);
    gates['first']!.complete('first');
    await first;
    expect(started.last, 'selected');
    expect(enqueue('selected'), same(selected));
    gates['selected']!.complete('selected');
    await selected;
    checkout.finish();
    expect(started.last, 'visible');
    gates['second']!.complete('second');
    await second;
    expect(started.last, 'hidden');
    gates['visible']!.complete('visible');
    gates['hidden']!.complete('hidden');
    await Future.wait([visible, hidden]);
    cart.finish();
    expect(activity.idle, isTrue);
    expect(started, hasLength(5));
  });

  test('failed shared request releases the slot for a manual retry', () async {
    final queue = ArtworkQueue<int>(ArtworkActivity(), limit: 1);
    final failed =
        queue.request('one', () async => throw TimeoutException('test'));
    expect(queue.request('one', () async => 2), same(failed));
    await expectLater(failed, throwsA(isA<TimeoutException>()));
    expect(await queue.request('one', () async => 3), 3);
  });

  test('cart and wishlist use one HTTP card lookup while loading together',
      () async {
    var count = 0;
    final response = Completer<http.Response>();
    final client = MockClient((req) {
      expect(req.url.path, '/api/marketplace-card-page');
      expect(req.url.queryParameters['cardId'], '24');
      count++;
      return response.future;
    });
    final cards = CardService(client: client);
    addTearDown(client.close);
    addTearDown(cards.dispose);
    final store = _LocalStore();
    final monitor = WishlistMonitorService(cards: cards, store: store);
    final cart = cards.fetchCard('24');
    final hydration = monitor.hydrateCard('guest', '24');
    response.complete(http.Response(
        '{"card":{"id":"24","name":"Test","imageUrl":"image"}}', 200));
    expect((await cart).name, 'Test');
    await hydration;
    expect(store.state['entries']['24']['name'], 'Test');
    expect((await cards.fetchCard('24')).name, 'Test');
    expect(count, 1);
  });

  testWidgets(
      'one private diagnostic at five seconds, none for fast or cancelled cards',
      (tester) async {
    final events = <Map<String, Object>>[];
    final activity = ArtworkActivity(report: events.add);
    const key = 'https://test.invalid/private-card-url';
    final slow = activity.watch(key, ArtworkSurface.checkout, selected: true);
    activity.stage(key, 'cacheLookup');
    activity.watch('fast', ArtworkSurface.cart).finish();
    activity.watch('gone', ArtworkSurface.checkout).finish(cancelled: true);
    await tester.pump(const Duration(milliseconds: 4999));
    expect(events, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(events.single['surface'], 'checkout');
    expect(events.single['stage'], 'cacheLookup');
    expect(events.single['pendingImages'], 1);
    expect(jsonEncode(events), isNot(contains(key)));
    await tester.pump(const Duration(seconds: 8));
    slow.finish();
    expect(events, hasLength(1));
    expect(activity.idle, isTrue);
  });

  testWidgets('hidden app pauses checkout stall reporting', (tester) async {
    final events = <Map<String, Object>>[];
    final activity = ArtworkActivity(report: events.add);
    final card = activity.watch('one', ArtworkSurface.checkout);
    activity.setForeground(false);
    await tester.pump(const Duration(seconds: 20));
    expect(events, isEmpty);
    activity.setForeground(true);
    await tester.pump(const Duration(seconds: 5));
    expect(events, hasLength(1));
    card.finish();
  });

  testWidgets('idle work yields to checkout, respects a deadline and cancels',
      (tester) async {
    final activity = ArtworkActivity();
    final actions = <String>[];
    final done = activity.beginDiscovery();
    activity.whenIdle(() => actions.add('idle'));
    activity.whenIdle(() => actions.add('deadline'),
        deadline: const Duration(seconds: 3));
    final cancel = activity.whenIdle(() => actions.add('cancelled'));
    cancel();
    done();
    await tester.pump(const Duration(milliseconds: 125));
    final card = activity.watch('card', ArtworkSurface.checkout);
    await tester.pump(const Duration(seconds: 3));
    expect(actions, ['deadline']);
    card.finish();
    await tester.pump(const Duration(milliseconds: 180));
    expect(actions, ['deadline', 'idle']);
  });
}

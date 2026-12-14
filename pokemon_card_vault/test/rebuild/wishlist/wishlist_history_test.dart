import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pokoin/rebuild/provider/card_price_history_provider.dart';
import 'package:pokoin/rebuild/service/card_price_history_service.dart';

Map<String, dynamic> payload(
        String condition, String language, List<Object?> days) =>
    {
      'rows':
          [], // the real API has empty rows: the graph must read series.days
      'series': {'days': days},
      'slice': {'condition': condition, 'language': language},
    };

void main() {
  test(
      'history reads the site daily median series with canonical ID and selected filters',
      () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/marketplace-card-sales');
      expect(request.url.queryParameters,
          {'cardId': '813462', 'condition': 'NM', 'language': 'EN'});
      return http.Response(
          jsonEncode(payload('NM', 'EN', [
            {'day': '2026-12-13', 'medianPkn': 279, 'minPkn': 134},
            {'day': '2026-09-27', 'medianPkn': 314, 'minPkn': 314},
            {'day': '2026-12-12', 'medianPkn': -1},
            {'day': '2026-02-31', 'medianPkn': 100},
          ])),
          200);
    });
    final provider = CardPriceHistoryProvider(client: client);
    addTearDown(() {
      provider.dispose();
      client.close();
    });
    final points = await provider.fetch('813462', 'NM', 'EN');
    expect(points.map((p) => p.medianPkn), [314.0, 279.0]);
    expect(points.last.day, DateTime.utc(2026, 12, 13));
  });
  test(
      'history cache separates condition and language; empty series stays empty',
      () async {
    var calls = 0;
    final client = MockClient((r) async {
      calls++;
      return http.Response(
          jsonEncode(payload(r.url.queryParameters['condition']!,
              r.url.queryParameters['language']!, [])),
          200);
    });
    final service = CardPriceHistoryService(
        provider: CardPriceHistoryProvider(client: client));
    addTearDown(() {
      service.dispose();
      client.close();
    });
    expect(await service.load('813462', 'NM', 'EN'), isEmpty);
    await service.load('813462', 'NM', 'EN');
    expect(calls, 1);
    await service.load('813462', 'SP', 'EN');
    await service.load('813462', 'NM', 'IT');
    expect(calls, 3);
  });
  test('wrong API slice is rejected instead of showing another condition',
      () async {
    final client = MockClient(
        (_) async => http.Response(jsonEncode(payload('SP', 'EN', [])), 200));
    final provider = CardPriceHistoryProvider(client: client);
    addTearDown(() {
      provider.dispose();
      client.close();
    });
    await expectLater(
        provider.fetch('813462', 'NM', 'EN'), throwsFormatException);
  });
  test('HTTP failure is an error, not a fabricated graph or an empty success',
      () async {
    final client = MockClient((_) async => http.Response('{}', 503));
    final provider = CardPriceHistoryProvider(client: client);
    addTearDown(() {
      provider.dispose();
      client.close();
    });
    await expectLater(provider.fetch('813462', 'NM', 'EN'), throwsStateError);
  });
}

import 'dart:convert';
import 'package:http/http.dart' as http;
import '../model/card_price_history.dart';
import '../constants/wishlist_constants.dart';
import 'marketplace_http_provider.dart';

/// Same public sold-history API as the site. No access to the alert minimum.
class CardPriceHistoryProvider {
  CardPriceHistoryProvider({http.Client? client, Uri? apiBase})
      : _client = client ?? http.Client(),
        _ownsClient = client == null,
        _base = apiBase ??
            Uri.parse(const String.fromEnvironment('MARKETPLACE_API_BASE_URL',
                defaultValue: 'https://api.pokoin.com'));
  final http.Client _client;
  final bool _ownsClient;
  final Uri _base;
  late final _http = MarketplaceHttpProvider(_client);

  Future<List<CardPriceHistoryPoint>> fetch(
      String id, String condition, String language) async {
    if (!RegExp(r'^\d+$').hasMatch(id) ||
        !wishlistConditions.contains(condition) ||
        !wishlistLanguages.contains(language)) {
      throw ArgumentError('Invalid history selection');
    }
    final response = await _http.get(
        _base.resolve('/api/marketplace-card-sales').replace(queryParameters: {
          'cardId': id,
          'condition': condition,
          'language': language
        }),
        timeout: const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError('Price history unavailable');
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data is! Map ||
        data['series'] is! Map ||
        (data['series'] as Map)['days'] is! List) {
      throw const FormatException('Missing daily sales series');
    }
    final slice = data['slice'];
    String normalize(Object? v) => v == 'Poor' ? 'PO' : '$v'.toUpperCase();
    if (slice is! Map ||
        normalize(slice['condition']) != condition ||
        normalize(slice['language']) != language) {
      throw const FormatException('Wrong history slice');
    }
    final days = <DateTime, CardPriceHistoryPoint>{};
    for (final raw in (data['series'] as Map)['days'] as List) {
      final point = CardPriceHistoryPoint.decode(raw);
      if (point != null) days[point.day] = point;
    }
    return List.unmodifiable(
        days.values.toList()..sort((a, b) => a.day.compareTo(b.day)));
  }

  void dispose() {
    _http.dispose();
    if (_ownsClient) _client.close();
  }
}

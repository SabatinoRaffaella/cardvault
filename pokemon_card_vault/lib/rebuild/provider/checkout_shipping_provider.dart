import 'dart:convert';
import 'package:http/http.dart' as http;
import '../model/checkout_shipping.dart';

/// Same public read-only route exposed by the web client. No payment/session POST.
class CheckoutShippingProvider {
  CheckoutShippingProvider({http.Client? client, Uri? base})
      : _client = client,
        _base = base ??
            Uri.parse(const String.fromEnvironment('MARKETPLACE_API_BASE_URL',
                defaultValue: 'https://api.pokoin.com'));
  final http.Client? _client;
  final Uri _base;

  Future<List<CheckoutShippingOption>> fetch(
      CheckoutShippingRequest request) async {
    final client = _client ?? http.Client();
    try {
      final response = await client
          .get(_base
              .resolve('/api/marketplace-shipping-options')
              .replace(queryParameters: {
            'fromCountry': request.fromCountry,
            'toCountry': request.toCountry,
            'cards': '${request.cards}',
            if (request.toPostalCode.isNotEmpty) 'toZip': request.toPostalCode,
          }))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw StateError('Shipping options unavailable');
      }
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map ||
          data['options'] is! List ||
          data['fromCountry'] != request.fromCountry ||
          data['toCountry'] != request.toCountry ||
          data['cards'] != request.cards) {
        throw const FormatException('Invalid shipping response');
      }
      final options = <CheckoutShippingOption>[];
      final seen = <String>{};
      for (final raw in data['options'] as List) {
        if (raw is! Map) throw const FormatException('Invalid shipping option');
        final id = raw['id'];
        if (id != 'tracked' && id != 'untracked') continue;
        final cents = raw['amountCents'];
        if (raw['currency'] != 'EUR' ||
            cents is! num ||
            !cents.isFinite ||
            cents < 0 ||
            cents != cents.round() ||
            cents > 100000000 ||
            raw['tracked'] != (id == 'tracked') ||
            !seen.add(id as String)) {
          throw const FormatException('Invalid EUR shipping price');
        }
        options.add(CheckoutShippingOption(
            id: id,
            amountCents: cents.toInt(),
            tracked: raw['tracked'] == true,
            carrier: '${raw['carrier'] ?? ''}',
            serviceName: '${raw['serviceName'] ?? ''}'));
      }
      return List.unmodifiable(options);
    } finally {
      if (_client == null) client.close();
    }
  }
}

import 'dart:convert';
import 'dart:async';
import '../constants/checkout_constants.dart';
import '../model/cart_item.dart';
import '../model/checkout_shipping.dart';
import '../model/shipping_address.dart';
import '../provider/checkout_shipping_provider.dart';

class CheckoutShippingService {
  CheckoutShippingService(
      {CheckoutShippingProvider? provider, DateTime Function()? now})
      : _provider = provider ?? CheckoutShippingProvider(),
        _now = now ?? DateTime.now;
  final CheckoutShippingProvider _provider;
  final DateTime Function() _now;
  final _cache = <CheckoutShippingRequest,
      ({DateTime at, List<CheckoutShippingOption> options})>{};
  final _pending =
      <CheckoutShippingRequest, Future<List<CheckoutShippingOption>>>{};
  int _scope = 0;
  int _loadVersion = 0, _active = 0;
  final _waiters = <Completer<void>>[];

  void clear() {
    _scope++;
    _loadVersion++;
    _cache.clear();
    _pending.clear();
    for (final waiter in _waiters) {
      waiter.complete();
    }
    _waiters.clear();
  }

  Future<List<CheckoutShippingOption>> _perform(
      CheckoutShippingRequest request, int scope) async {
    while (_active >= 2 && scope == _scope) {
      final waiter = Completer<void>();
      _waiters.add(waiter);
      await waiter.future;
    }
    if (scope != _scope) throw StateError('Shipping session changed');
    _active++;
    try {
      return await _provider.fetch(request);
    } finally {
      _active--;
      if (_waiters.isNotEmpty) _waiters.removeAt(0).complete();
    }
  }

  static int? itemsEuroCents(Iterable<ListingCartItem> items) {
    var total = 0;
    for (final item in items) {
      final amount = item.listing.pricePkn *
          item.quantity *
          100 /
          CheckoutConstants.previewPknPerEuro;
      if (!amount.isFinite || amount < 0 || amount > 9007199254740991) {
        return null;
      }
      total += amount.round();
    }
    return total;
  }

  static List<CheckoutParcel> parcels(
      List<ListingCartItem> items, ShippingAddress address) {
    final groups = <String, List<ListingCartItem>>{};
    for (final item in items) {
      final raw = item.listing.sourceData;
      final uid = '${raw['sellerUid'] ?? raw['sellerId'] ?? ''}'.trim();
      final key = jsonEncode([
        uid.isEmpty ? 'listing:${item.listing.id}' : uid,
        item.listing.country.trim().toUpperCase()
      ]);
      groups.putIfAbsent(key, () => []).add(item);
    }
    return [
      for (final entry in groups.entries)
        CheckoutParcel(
            id: entry.key,
            sellerName: entry.value.first.listing.sellerName,
            cardNames: List.unmodifiable(
                entry.value.map((item) => item.card.name).toSet()),
            listingIds:
                List.unmodifiable(entry.value.map((item) => item.listing.id)),
            identityKnown:
                '${entry.value.first.listing.sourceData['sellerUid'] ?? entry.value.first.listing.sourceData['sellerId'] ?? ''}'
                    .trim()
                    .isNotEmpty,
            request: CheckoutShippingRequest(
                fromCountry:
                    entry.value.first.listing.country.trim().toUpperCase(),
                toCountry: address.countryCode.trim().toUpperCase(),
                toPostalCode: address.postalCode.trim(),
                cards: entry.value.fold(0, (n, item) => n + item.quantity)))
    ];
  }

  Future<List<CheckoutShippingOption>> _fetch(CheckoutShippingRequest request) {
    final cached = _cache[request];
    if (cached != null &&
        _now().difference(cached.at) < CheckoutConstants.shippingCacheAge) {
      return Future.value(cached.options);
    }
    final scope = _scope;
    return _pending.putIfAbsent(
        request,
        () => _perform(request, scope).then((options) {
              if (scope == _scope) {
                if (_cache.length >= 64) _cache.remove(_cache.keys.first);
                _cache[request] = (at: _now(), options: options);
              }
              return options;
            }).whenComplete(() {
              if (scope == _scope) _pending.remove(request);
            }));
  }

  Future<List<CheckoutParcelQuote>> load(List<CheckoutParcel> parcels) async {
    final version = ++_loadVersion;
    final result = List<CheckoutParcelQuote?>.filled(parcels.length, null);
    var next = 0;
    Future<void> worker() async {
      while (next < parcels.length && version == _loadVersion) {
        final index = next++;
        final parcel = parcels[index];
        if (!parcel.canQuote) {
          result[index] = CheckoutParcelQuote(parcel: parcel);
          continue;
        }
        try {
          result[index] = CheckoutParcelQuote(
              parcel: parcel, options: await _fetch(parcel.request));
        } catch (_) {
          result[index] = CheckoutParcelQuote(parcel: parcel, failed: true);
        }
      }
    }

    await Future.wait([worker(), worker()]);
    return List.unmodifiable(result.whereType<CheckoutParcelQuote>());
  }

  static List<CheckoutShippingChoice> choices(List<CheckoutParcelQuote> quotes,
      {required bool allowUntracked}) {
    if (quotes.isEmpty ||
        quotes.any((quote) => quote.failed || !quote.parcel.canQuote)) {
      return const [];
    }
    return [
      for (final id in ['tracked', if (allowUntracked) 'untracked'])
        if (quotes
            .every((quote) => quote.options.any((option) => option.id == id)))
          CheckoutShippingChoice(
              id: id,
              parcels: quotes.length,
              amountCents: quotes.fold(
                  0,
                  (n, quote) =>
                      n +
                      quote.options
                          .firstWhere((option) => option.id == id)
                          .amountCents))
    ];
  }
}

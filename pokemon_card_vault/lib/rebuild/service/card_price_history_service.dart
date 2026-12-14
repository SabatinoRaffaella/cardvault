import '../model/card_price_history.dart';
import '../provider/card_price_history_provider.dart';

class CardPriceHistoryService {
  CardPriceHistoryService({CardPriceHistoryProvider? provider})
      : _provider = provider ?? CardPriceHistoryProvider();
  final CardPriceHistoryProvider _provider;
  final _cache =
      <String, ({DateTime at, List<CardPriceHistoryPoint> points})>{};
  final _pending = <String, Future<List<CardPriceHistoryPoint>>>{};
  bool _disposed = false;
  Future<List<CardPriceHistoryPoint>> load(
      String id, String condition, String language,
      {bool force = false}) {
    if (_disposed) return Future.error(StateError('History service disposed'));
    final key = '$id:$condition:$language';
    final cached = _cache[key];
    if (!force &&
        cached != null &&
        DateTime.now().difference(cached.at) < const Duration(minutes: 5)) {
      return Future.value(cached.points);
    }
    return _pending.putIfAbsent(
        key,
        () => _provider.fetch(id, condition, language).then((points) {
              if (!_disposed) {
                _cache.remove(key);
                if (_cache.length >= 40) _cache.remove(_cache.keys.first);
                _cache[key] = (at: DateTime.now(), points: points);
              }
              return points;
            }).whenComplete(() {
              _pending.remove(key);
            }));
  }

  void dispose() {
    _disposed = true;
    _cache.clear();
    _provider.dispose();
  }
}

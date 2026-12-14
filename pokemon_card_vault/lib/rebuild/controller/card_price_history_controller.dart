import 'package:flutter/foundation.dart';
import '../model/card_price_history.dart';
import '../service/card_price_history_service.dart';

class CardPriceHistoryController extends ChangeNotifier {
  CardPriceHistoryController({required CardPriceHistoryService service})
      : _service = service;
  final CardPriceHistoryService _service;
  List<CardPriceHistoryPoint> points = [];
  bool loading = false, hasError = false, _disposed = false;
  int _revision = 0;
  String? _key;
  Future<void> load(String id, String condition, String language,
      {bool force = false}) async {
    if (_disposed) return;
    final revision = ++_revision;
    final key = '$id:$condition:$language';
    if (_key != key) points = [];
    _key = key;
    loading = true;
    hasError = false;
    notifyListeners();
    try {
      final result = await _service.load(id, condition, language, force: force);
      if (_disposed || revision != _revision) return;
      points = result;
    } catch (_) {
      if (_disposed || revision != _revision) return;
      hasError = true;
    }
    loading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_revision;
    super.dispose();
  }
}

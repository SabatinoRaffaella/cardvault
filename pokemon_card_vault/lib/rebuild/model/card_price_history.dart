class CardPriceHistoryPoint {
  const CardPriceHistoryPoint({required this.day, required this.medianPkn});
  final DateTime day;
  final double medianPkn;

  static CardPriceHistoryPoint? decode(Object? value) {
    if (value is! Map) return null;
    final dayText = value['day'];
    if (dayText is! String ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dayText)) {
      return null;
    }
    final day = DateTime.tryParse('${dayText}T00:00:00Z');
    final price = value['medianPkn'];
    if (day == null ||
        day.toIso8601String().substring(0, 10) != dayText ||
        price is! num ||
        !price.isFinite ||
        price <= 0) {
      return null;
    }
    return CardPriceHistoryPoint(day: day, medianPkn: price.toDouble());
  }
}

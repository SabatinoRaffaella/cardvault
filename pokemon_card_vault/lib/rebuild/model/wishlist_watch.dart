import '../constants/wishlist_constants.dart';

class WishlistWatch {
  const WishlistWatch(
      {required this.id,
      this.name = '',
      this.image = '',
      this.condition = 'NM',
      this.language = 'EN',
      this.minimum,
      this.current,
      this.checkedAt,
      this.nextCheck,
      this.points = const [],
      this.error});
  final String id, name, image, condition, language;
  // Hundredths of PKN: comparison does not depend on floating point rounding.
  final int? minimum, current, checkedAt, nextCheck;
  final List<({int time, int price})> points;
  final String? error;
  factory WishlistWatch.fromJson(Map value) {
    String text(String key, [String fallback = '']) =>
        value[key] is String ? (value[key] as String).trim() : fallback;
    int? positive(Object? n) =>
        n is num && n.isFinite && n.toInt() > 0 ? n.toInt() : null;
    final rawCondition = text('condition', 'NM').toUpperCase();
    final rawLanguage = text('language', 'EN').toUpperCase();
    final validFilters = wishlistConditions.contains(rawCondition) &&
        wishlistLanguages.contains(rawLanguage);
    final points = <({int time, int price})>[];
    if (validFilters && value['points'] is List) {
      for (final p in value['points'] as List) {
        if (p is! Map) continue;
        final time = positive(p['time']), price = positive(p['price']);
        if (time != null && price != null) {
          points.add((time: time, price: price));
        }
      }
    }
    // An invalid old filter starts a fresh baseline, never a comparison against
    // prices recorded for a different condition/language. Bad chart samples do
    // not prevent the saved card itself from loading.
    return WishlistWatch(
        id: text('id'),
        name: text('name'),
        image: text('image'),
        condition:
            wishlistConditions.contains(rawCondition) ? rawCondition : 'NM',
        language: wishlistLanguages.contains(rawLanguage) ? rawLanguage : 'EN',
        minimum: validFilters ? positive(value['minimum']) : null,
        current: validFilters ? positive(value['current']) : null,
        checkedAt: validFilters ? positive(value['checkedAt']) : null,
        nextCheck: validFilters ? positive(value['nextCheck']) : null,
        error: value['error'] is String ? value['error'] as String : null,
        points:
            points.length > 60 ? points.sublist(points.length - 60) : points);
  }
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'image': image,
        'condition': condition,
        'language': language,
        'minimum': minimum,
        'current': current,
        'checkedAt': checkedAt,
        'nextCheck': nextCheck,
        'error': error,
        'points': [
          for (final p in points) {'time': p.time, 'price': p.price}
        ]
      };
}

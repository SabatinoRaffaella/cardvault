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
  factory WishlistWatch.fromJson(Map value) => WishlistWatch(
          id: value['id'] as String,
          name: value['name'] as String? ?? '',
          image: value['image'] as String? ?? '',
          condition: value['condition'] as String? ?? 'NM',
          language: value['language'] as String? ?? 'EN',
          minimum: value['minimum'] as int?,
          current: value['current'] as int?,
          checkedAt: value['checkedAt'] as int?,
          nextCheck: value['nextCheck'] as int?,
          error: value['error'] as String?,
          points: [
            for (final p in value['points'] as List? ?? [])
              (time: (p as Map)['time'] as int, price: p['price'] as int)
          ]);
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

enum PriceCheckFrequency { daily, weekly, monthly }

class NotificationPreferences {
  const NotificationPreferences(
      {this.inApp = true,
      this.phone = false,
      this.frequency = PriceCheckFrequency.daily,
      this.hour = 20,
      this.minute = 0,
      this.weekday = 1,
      this.monthDay = 1});
  final bool inApp, phone;
  final PriceCheckFrequency frequency;
  final int hour, minute, weekday, monthDay;
  NotificationPreferences copyWith(
          {bool? inApp,
          bool? phone,
          PriceCheckFrequency? frequency,
          int? hour,
          int? minute,
          int? weekday,
          int? monthDay}) =>
      NotificationPreferences(
          inApp: inApp ?? this.inApp,
          phone: phone ?? this.phone,
          frequency: frequency ?? this.frequency,
          hour: hour ?? this.hour,
          minute: minute ?? this.minute,
          weekday: weekday ?? this.weekday,
          monthDay: monthDay ?? this.monthDay);
  Map<String, dynamic> toJson() => {
        'version': 1,
        'inApp': inApp,
        'phone': phone,
        'frequency': frequency.name,
        'hour': hour,
        'minute': minute,
        'weekday': weekday,
        'monthDay': monthDay
      };
  factory NotificationPreferences.fromJson(Map value) {
    int number(String key, int fallback, int min, int max) {
      final n = value[key];
      return n is int && n >= min && n <= max ? n : fallback;
    }

    return NotificationPreferences(
        inApp: value['inApp'] != false,
        phone: value['phone'] == true,
        frequency: PriceCheckFrequency.values.firstWhere(
            (f) => f.name == value['frequency'],
            orElse: () => PriceCheckFrequency.daily),
        hour: number('hour', 20, 0, 23),
        minute: number('minute', 0, 0, 59),
        weekday: number('weekday', 1, 1, 7),
        monthDay: number('monthDay', 1, 1, 28));
  }
}

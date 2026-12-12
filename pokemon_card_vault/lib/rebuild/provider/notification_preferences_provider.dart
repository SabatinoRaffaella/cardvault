import 'package:hive_flutter/hive_flutter.dart';
import '../model/notification_preferences.dart';
import 'wishlist_monitor_provider.dart';

/// Migra le preferenze esistenti nell'archivio condiviso con il worker Android.
class NotificationPreferencesProvider {
  Future<Box<Map>> _box() async {
    await Hive.initFlutter();
    const name = 'rebuild_notification_preferences_v1';
    return Hive.isBoxOpen(name) ? Hive.box<Map>(name) : Hive.openBox<Map>(name);
  }

  Future<NotificationPreferences> read() async {
    final snapshot = await WishlistMonitorProvider().read();
    if (snapshot['preferences'] is Map) {
      return NotificationPreferences.fromJson(snapshot['preferences'] as Map);
    }
    final value = (await _box()).get('preferences');
    final preferences = value == null
        ? const NotificationPreferences()
        : NotificationPreferences.fromJson(value);
    await write(preferences);
    return preferences;
  }

  Future<void> write(NotificationPreferences value) async {
    await WishlistMonitorProvider().update((s) {
      s['preferences'] = value.toJson();
    });
  }
}

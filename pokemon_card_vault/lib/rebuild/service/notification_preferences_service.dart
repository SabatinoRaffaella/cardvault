import '../model/notification_preferences.dart';
import '../provider/notification_preferences_provider.dart';
import 'wishlist_monitor_service.dart';
import 'wishlist_background_service.dart';

class NotificationPermissionDenied implements Exception {}

class NotificationPreferencesService {
  NotificationPreferencesService({NotificationPreferencesProvider? provider})
      : _provider = provider ?? NotificationPreferencesProvider();
  final NotificationPreferencesProvider _provider;
  Future<NotificationPreferences> load() => _provider.read();
  Future<void> save(NotificationPreferences value) async {
    final monitor = WishlistMonitorService();
    if (value.phone && !await monitor.alerts.requestPermission()) {
      throw NotificationPermissionDenied();
    }
    await monitor.configure(value);
    await WishlistBackgroundService.start();
  }
}

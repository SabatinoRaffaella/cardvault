import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';
import 'wishlist_monitor_service.dart';

@pragma('vm:entry-point')
void wishlistCallbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    WidgetsFlutterBinding.ensureInitialized();
    if (task != WishlistBackgroundService.task) return true;
    try {
      return await WishlistMonitorService().run();
    } catch (_) {
      return false;
    }
  });
}

class WishlistBackgroundService {
  static const task = 'pokoin.wishlist.minimum.v1';
  static Future<void>? _ready;
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static Future<void> start() async {
    if (!supported) return;
    await (_ready ??= Workmanager()
        .initialize(wishlistCallbackDispatcher)
        .catchError((Object error) {
      _ready = null;
      throw error;
    }));
    await Workmanager().registerPeriodicTask(task, task,
        frequency: const Duration(minutes: 15),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep);
  }
}

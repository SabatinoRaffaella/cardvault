import 'dart:ui' show Color;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class WishlistAlertProvider {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  Future<void> initialize() async {
    if (!supported) return;
    await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('ic_wishlist_notification')));
  }

  Future<bool> requestPermission() async {
    if (!supported) return false;
    await initialize();
    return await _plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission() ??
        false;
  }

  Future<void> show(int id, String title, String body) async {
    if (!supported) return;
    await initialize();
    await _plugin.show(
        id,
        title,
        body,
        const NotificationDetails(
            android: AndroidNotificationDetails(
                'wishlist_new_minimum_v1', 'Nuovi minimi Wishlist',
                channelDescription:
                    'Ribassi sotto il minimo già osservato per condizione e lingua',
                importance: Importance.defaultImportance,
                priority: Priority.defaultPriority,
                visibility: NotificationVisibility.private,
                color: Color(0xFF16856B))));
  }

  Future<void> cancel(int id) async {
    if (supported) {
      await initialize();
      await _plugin.cancel(id);
    }
  }
}

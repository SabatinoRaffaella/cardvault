import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../model/app_notification.dart';
import '../model/notification_preferences.dart';
import '../model/wishlist_watch.dart';
import '../provider/account_provider.dart';
import '../provider/card_provider.dart';
import '../provider/wishlist_alert_provider.dart';
import '../provider/wishlist_monitor_provider.dart';
import '../provider/wishlist_provider.dart';
import 'card_service.dart';

class WishlistMonitorService {
  WishlistMonitorService(
      {WishlistMonitorProvider? store,
      CardService? cards,
      WishlistAlertProvider? alerts,
      CardProvider Function()? cardProvider})
      : _cards = cards,
        store = store ?? WishlistMonitorProvider(),
        alerts = alerts ?? WishlistAlertProvider(),
        _cardProvider = cardProvider ?? (() => CardProvider());
  final WishlistMonitorProvider store;
  final WishlistAlertProvider alerts;
  final CardService? _cards;
  final CardProvider Function() _cardProvider;
  static Map<String, dynamic> entries(Map s) =>
      Map<String, dynamic>.from(s['entries'] as Map? ?? {});
  static List<dynamic> notices(Map s) =>
      List<dynamic>.from(s['notices'] as List? ?? []);
  static NotificationPreferences preferences(Map s) =>
      NotificationPreferences.fromJson(s['preferences'] as Map? ?? {});

  /// Metadata is independent of offer availability and chart samples.
  Future<void> hydrateCard(String context, String id) async {
    final provider = _cards == null ? _cardProvider() : null;
    try {
      final card = await (_cards?.fetchCard(id) ?? provider!.fetchCard(id));
      await store.update((s) {
        if (s['context'] != context) return;
        final rows = entries(s);
        final row = rows[id];
        if (row is! Map) return;
        row['name'] = card.name;
        row['image'] = card.imageUrl;
        s['entries'] = rows;
      });
    } finally {
      provider?.dispose();
    }
  }

  Future<void> sync(String? context, Set<String> ids) async {
    final oldState = await store.read();
    await store.update((s) {
      if (s['context'] != context) {
        // Private observations and diary are never carried to another account.
        final prefs = s['preferences'];
        s.clear();
        s['preferences'] = prefs;
        s['context'] = context;
        s['revision'] = DateTime.now().microsecondsSinceEpoch;
      }
      _reconcile(s, ids);
    });
    await _cancelRemoved(oldState);
  }

  Future<void> _cancelRemoved(Map old) async {
    if (notices(old).isEmpty) return;
    final latest = await store.read();
    final remaining = notices(latest).map((n) => (n as Map)['id']).toSet();
    for (final n in notices(old)) {
      final id = (n as Map)['id'] as String;
      if (!remaining.contains(id)) {
        await alerts.cancel(notificationId(id));
      }
    }
  }

  Future<void> forget(String context, String id) async {
    final old = await store.read();
    await store.update((s) {
      if (s['context'] != context) return;
      final ids = entries(s).keys.toSet()..remove(id);
      _reconcile(s, ids);
    });
    await _cancelRemoved(old);
  }

  static void _reconcile(Map<String, dynamic> s, Set<String> ids) {
    final rows = entries(s);
    final valid = ids.where((id) => RegExp(r'^\d+$').hasMatch(id)).toSet();
    if (rows.keys.toSet().difference(valid).isEmpty &&
        valid.difference(rows.keys.toSet()).isEmpty) {
      return;
    }
    rows.removeWhere((id, _) => !valid.contains(id));
    for (final id in valid) {
      rows.putIfAbsent(id, () => WishlistWatch(id: id).toJson());
    }
    s['entries'] = rows;
    s['notices'] =
        notices(s).where((n) => valid.contains((n as Map)['cardId'])).toList();
    s['revision'] = (s['revision'] as int? ?? 0) + 1;
  }

  Future<void> configure(NotificationPreferences value) => store.update((s) {
        if (jsonEncode(s['preferences']) == jsonEncode(value.toJson())) return;
        s['preferences'] = value.toJson();
        if (!value.phone) {
          final list = notices(s);
          for (final n in list) {
            (n as Map)['phonePending'] = false;
          }
          s['notices'] = list;
        }
        final rows = entries(s);
        for (final row in rows.values) {
          (row as Map)['nextCheck'] = null;
        }
        s['entries'] = rows;
        s['revision'] = (s['revision'] as int? ?? 0) + 1;
      });
  Future<void> select(String id, String condition, String language) async {
    final oldState = await store.read();
    await store.update((s) {
      final rows = entries(s);
      if (!rows.containsKey(id)) return;
      final old = WishlistWatch.fromJson(rows[id] as Map);
      if (old.condition == condition && old.language == language) return;
      rows[id] = WishlistWatch(
              id: id,
              name: old.name,
              image: old.image,
              condition: condition,
              language: language)
          .toJson();
      s['entries'] = rows;
      s['notices'] =
          notices(s).where((n) => (n as Map)['cardId'] != id).toList();
      s['revision'] = (s['revision'] as int? ?? 0) + 1;
    });
    await _cancelRemoved(oldState);
  }

  Future<void> dismiss(String id) => store.update((s) {
        s['notices'] = notices(s).where((n) => (n as Map)['id'] != id).toList();
      });

  /// A calendar slot, not a 30-day approximation for monthly schedules.
  static DateTime nextSlot(DateTime now, NotificationPreferences p) {
    var next = DateTime(now.year, now.month, now.day, p.hour, p.minute);
    if (p.frequency == PriceCheckFrequency.monthly) {
      next = DateTime(now.year, now.month, p.monthDay, p.hour, p.minute);
      if (!next.isAfter(now)) {
        next = DateTime(now.year, now.month + 1, p.monthDay, p.hour, p.minute);
      }
    } else {
      if (p.frequency == PriceCheckFrequency.weekly) {
        next = DateTime(now.year, now.month,
            now.day + (p.weekday - now.weekday + 7) % 7, p.hour, p.minute);
      }
      if (!next.isAfter(now)) {
        next = DateTime(
            next.year,
            next.month,
            next.day + (p.frequency == PriceCheckFrequency.weekly ? 7 : 1),
            p.hour,
            p.minute);
      }
    }
    return next;
  }

  static String condition(String value) => switch (value.trim().toUpperCase()) {
        'POOR' || 'PO' => 'PO',
        'PLAYED' || 'PL' || 'HP' => 'PL',
        'MODERATELY PLAYED' || 'MP' => 'MP',
        'SLIGHTLY PLAYED' || 'SP' || 'LP' => 'SP',
        'NEAR MINT' || 'NM' => 'NM',
        'MINT' || 'M' => 'M',
        _ => value.toUpperCase(),
      };

  static bool hasWork(Map state, DateTime now, {bool force = false}) {
    final prefs = preferences(state);
    if ((!prefs.inApp && !prefs.phone) ||
        (state['leaseUntil'] as int? ?? 0) > now.millisecondsSinceEpoch) {
      return false;
    }
    if (prefs.phone &&
        notices(state)
            .any((item) => item is Map && item['phonePending'] == true)) {
      return true;
    }
    return entries(state).values.any((row) =>
        row is Map &&
        (force ||
            row['nextCheck'] is! int ||
            (row['nextCheck'] as int) <= now.millisecondsSinceEpoch));
  }

  Future<bool> run({bool force = false}) async {
    final initial = await store.read();
    final context = initial['context'] as String?;
    if (context == null || !hasWork(initial, DateTime.now(), force: force)) {
      return true;
    }
    if (context != 'guest') {
      // Refresh membership using the restored Firebase session. Never monitor
      // a previous user's cards or remotely removed cards from a stale mirror.
      await AccountProvider().initialize();
      final user = await FirebaseAuth.instance
          .authStateChanges()
          .first
          .timeout(const Duration(seconds: 12));
      if (user?.uid != context) return true;
      final ids = await WishlistProvider().readUser(context);
      await store.update((s) {
        if (s['context'] == context) _reconcile(s, ids);
      });
      await _cancelRemoved(initial);
    }
    final now = DateTime.now();
    final lease = now.microsecondsSinceEpoch;
    final plan = await store.update<Map<String, dynamic>?>((s) {
      if (s['context'] != context || !hasWork(s, now, force: force)) {
        return null;
      }
      s['lease'] = lease;
      s['leaseUntil'] =
          now.add(const Duration(minutes: 4)).millisecondsSinceEpoch;
      return Map<String, dynamic>.from(s);
    });
    if (plan == null) return true;
    final revision = plan['revision'];
    final prefs = preferences(plan);
    final provider = _cardProvider();
    var success = true;
    try {
      final due = entries(plan)
          .values
          .map((row) => WishlistWatch.fromJson(row as Map))
          .where(
              (w) => force || (w.nextCheck ?? 0) <= now.millisecondsSinceEpoch)
          .toList()
        ..sort((a, b) => (a.nextCheck ?? 0).compareTo(b.nextCheck ?? 0));
      // Bound API load and worker duration, continuing remaining cards next tick.
      for (final watch in due.take(5)) {
        try {
          final listings = (await provider.fetchWishlistListings(watch.id))
              .where((l) =>
                  condition(l.condition) == watch.condition &&
                  l.language.toUpperCase() == watch.language);
          int? price;
          for (final l in listings) {
            final value = (l.pricePkn * 100).round();
            if (value > 0 && (price == null || value < price)) price = value;
          }
          var name = watch.name, image = watch.image;
          if (name.isEmpty) {
            try {
              final card = await (_cards?.fetchCard(watch.id) ??
                  provider.fetchCard(watch.id));
              name = card.name;
              image = card.imageUrl;
            } catch (_) {
              /* A metadata failure must not discard a valid quote. */
            }
          }
          final checked = DateTime.now();
          final points = [
            ...watch.points,
            if (price != null)
              (time: checked.millisecondsSinceEpoch, price: price)
          ];
          final next = WishlistWatch(
              id: watch.id,
              name: name,
              image: image,
              condition: watch.condition,
              language: watch.language,
              minimum: price == null
                  ? watch.minimum
                  : (watch.minimum == null || price < watch.minimum!
                      ? price
                      : watch.minimum),
              current: price,
              checkedAt: checked.millisecondsSinceEpoch,
              nextCheck: nextSlot(checked, prefs).millisecondsSinceEpoch,
              points: points.length > 60
                  ? points.sublist(points.length - 60)
                  : points);
          await store.update((s) {
            if (s['context'] != context ||
                s['revision'] != revision ||
                s['lease'] != lease) {
              return;
            }
            final rows = entries(s);
            if (!rows.containsKey(watch.id)) return;
            final stored = rows[watch.id] as Map;
            final updated = next.toJson();
            if (next.name.isEmpty) updated['name'] = stored['name'] ?? '';
            if (next.image.isEmpty) updated['image'] = stored['image'] ?? '';
            rows[watch.id] = updated;
            s['entries'] = rows;
            if (price != null &&
                watch.minimum != null &&
                price < watch.minimum!) {
              final id =
                  '${watch.id}:${watch.condition}:${watch.language}:$price';
              final list = notices(s);
              if (!list.any((n) => (n as Map)['id'] == id)) {
                final title =
                    '${name.isEmpty ? 'Carta #${watch.id}' : name}: nuovo minimo';
                list.insert(0, {
                  'id': id,
                  'cardId': watch.id,
                  'title': title,
                  'message':
                      '${(watch.minimum! / 100).toStringAsFixed(2)} → ${(price / 100).toStringAsFixed(2)} PKN · ${watch.condition} · ${watch.language}',
                  'time': checked.millisecondsSinceEpoch,
                  'inApp': prefs.inApp,
                  'phonePending': prefs.phone
                });
              }
              s['notices'] = list.take(100).toList();
            }
          });
        } catch (_) {
          success = false;
          await store.update((s) {
            if (s['context'] != context || s['revision'] != revision) return;
            final rows = entries(s);
            final row = rows[watch.id] as Map?;
            if (row != null) {
              row['error'] =
                  'Prezzi non disponibili. Il minimo precedente è conservato.';
              row['nextCheck'] = DateTime.now()
                  .add(const Duration(minutes: 30))
                  .millisecondsSinceEpoch;
              s['entries'] = rows;
            }
          });
        }
      }
      // Outbox survives process death; a stable Android notification ID makes
      // retries replace the same alert instead of showing duplicate alerts.
      final latest = await store.read();
      if (latest['context'] == context &&
          latest['revision'] == revision &&
          preferences(latest).phone) {
        for (final raw in notices(latest)) {
          final notice = raw as Map;
          if (notice['phonePending'] != true) continue;
          final id = notice['id'] as String;
          final before = await store.read();
          if (before['context'] != context ||
              before['revision'] != revision ||
              !preferences(before).phone ||
              !notices(before).any((n) => (n as Map)['id'] == id)) {
            break;
          }
          await alerts.show(notificationId(id), notice['title'] as String,
              notice['message'] as String);
          final retained = await store.update((s) {
            if (s['context'] != context ||
                s['revision'] != revision ||
                !preferences(s).phone) {
              return false;
            }
            final list = notices(s);
            if (!list.any((n) => (n as Map)['id'] == id)) return false;
            for (final n in list) {
              if ((n as Map)['id'] == id) n['phonePending'] = false;
            }
            s['notices'] = list;
            return true;
          });
          if (!retained) {
            await alerts.cancel(notificationId(id));
          }
        }
      }
    } finally {
      provider.dispose();
      await store.update((s) {
        if (s['lease'] == lease) {
          s.remove('lease');
          s.remove('leaseUntil');
        }
      });
    }
    return success;
  }

  static int notificationId(String id) =>
      int.parse(sha256.convert(utf8.encode(id)).toString().substring(0, 7),
          radix: 16);
  static List<AppNotification> diary(Map s) => [
        for (final raw in notices(s))
          if ((raw as Map)['inApp'] == true)
            AppNotification(
                id: raw['id'] as String,
                title: raw['title'] as String,
                message: raw['message'] as String,
                category: NotificationCategory.offers)
      ];
}

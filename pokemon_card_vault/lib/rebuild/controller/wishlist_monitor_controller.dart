import 'dart:async';
import 'package:flutter/foundation.dart';
import '../cache/artwork_activity.dart';
import '../service/card_service.dart';
import '../model/account.dart';
import '../model/app_notification.dart';
import '../model/wishlist_watch.dart';
import '../service/wishlist_background_service.dart';
import '../service/wishlist_monitor_service.dart';
import '../service/notification_preferences_service.dart';
import 'account_controller.dart';
import 'wishlist_controller.dart';
import 'card_price_history_controller.dart';
import '../service/card_price_history_service.dart';

class WishlistMonitorController extends ChangeNotifier {
  WishlistMonitorController(
      {required this.wishlist, required this.account, CardService? cards})
      : service = WishlistMonitorService(cards: cards);
  final WishlistController wishlist;
  final AccountController account;
  final WishlistMonitorService service;
  final _priceHistory = CardPriceHistoryService();
  CardPriceHistoryController createPriceHistory() =>
      CardPriceHistoryController(service: _priceHistory);
  List<WishlistWatch> watches = [];
  List<AppNotification> notifications = [];
  String? error;
  bool loading = true, checking = false, _disposed = false, _started = false;
  Timer? _timer;
  VoidCallback? _cancelDeferred;
  bool _wishlistVisible = false;
  bool _forceNextSync = false;
  bool _needsCheck = true;
  late final Future<void> _ready;
  Future<void> _syncQueue = Future.value();
  String? _signature;
  String? _sourceContext;
  int _revision = 0;
  void start() {
    if (_started) return;
    _started = true;
    _ready = _initialize();
    wishlist.addListener(_sync);
    account.addListener(_sync);
    _sync();
    _timer = Timer.periodic(const Duration(seconds: 30),
        (_) => unawaited(refresh(ifChanged: true)));
  }

  Future<void> _initialize() async {
    try {
      await NotificationPreferencesService().load();
      await WishlistBackgroundService.start();
    } catch (_) {
      if (!_disposed) {
        error = 'Monitoraggio non disponibile. Riprova.';
        loading = false;
        notifyListeners();
      }
    }
  }

  void setWishlistVisible(bool visible) {
    _wishlistVisible = visible;
    if (visible && _cancelDeferred != null) {
      _cancelDeferred!();
      _cancelDeferred = null;
      _startMonitoring(_revision);
    }
  }

  void _startMonitoring(int revision) {
    if (_disposed || revision != _revision || _sourceContext == null) return;
    _cancelDeferred = null;
    final force = _forceNextSync;
    _forceNextSync = false;
    unawaited(_hydrateCards(revision));
    if (force || _needsCheck) unawaited(check(force: force));
  }

  void _sync() {
    if (_disposed) return;
    final session = account.session;
    if (session.status == AccountStatus.restoring) return;
    final context = !session.canBrowse ? null : session.user?.id ?? 'guest';
    final ready = context != null &&
        !wishlist.loading &&
        wishlist.error == null &&
        wishlist.userId == session.user?.id;
    final ids = ready ? wishlist.ids : <String>{};
    if (context != null && !ready) {
      _cancelDeferred?.call();
      _cancelDeferred = null;
      ++_revision;
      _signature = null;
      watches = [];
      notifications = [];
      loading = wishlist.loading;
      error = wishlist.error;
      notifyListeners();
      return;
    }
    // Keep an existing membership while a same-user retry is loading, but
    // disable background activity during logout/restoration or account change.
    final activeContext = ready ? context : null;
    final signature = '$activeContext:${(ids.toList()..sort()).join(',')}';
    if (signature == _signature) return;
    _cancelDeferred?.call();
    _cancelDeferred = null;
    _signature = signature;
    final revision = ++_revision;
    final previous = _sourceContext == activeContext
        ? {for (final watch in watches) watch.id: watch}
        : <String, WishlistWatch>{};
    _sourceContext = activeContext;
    _needsCheck = true;
    watches = [
      for (final id in (ids.toList()..sort()))
        previous[id] ?? WishlistWatch(id: id)
    ];
    notifications = [];
    // Membership comes from the actual wishlist, never from the price cache.
    loading = false;
    error = null;
    notifyListeners();
    _syncQueue = _syncQueue.catchError((Object _) {}).then((_) async {
      if (_disposed || revision != _revision) return;
      await service.sync(activeContext, ids);
      if (!_disposed && revision == _revision) {
        await refresh();
        await _ready;
        if (_disposed || revision != _revision || activeContext == null) return;
        if (_wishlistVisible || _forceNextSync) {
          _startMonitoring(revision);
        } else {
          _cancelDeferred = ArtworkActivity.shared.whenIdle(
              () => _startMonitoring(revision),
              deadline: const Duration(seconds: 3));
        }
      }
    }).catchError((Object _) {
      if (!_disposed && revision == _revision) {
        error = 'Impossibile aggiornare il monitoraggio.';
        _signature = null;
        loading = false;
        notifyListeners();
      }
    });
  }

  Future<void> refresh({bool ifChanged = false}) async {
    final revision = _revision;
    try {
      if (ifChanged && (checking || !await service.store.hasChanges())) return;
      final state = await service.store.read();
      if (_disposed || revision != _revision) return;
      final expected = !account.session.canBrowse
          ? null
          : account.session.user?.id ?? 'guest';
      if (state['context'] != expected) return;
      _needsCheck = WishlistMonitorService.hasWork(state, DateTime.now());
      final saved = <String, WishlistWatch>{};
      for (final row
          in WishlistMonitorService.entries(state).values.whereType<Map>()) {
        final watch = WishlistWatch.fromJson(row);
        saved[watch.id] = watch;
      }
      if (!wishlist.loading && wishlist.userId == account.session.user?.id) {
        watches = [
          for (final id in (wishlist.ids.toList()..sort()))
            saved[id] ?? WishlistWatch(id: id)
        ];
      }
      notifications = WishlistMonitorService.diary(state);
      loading = false;
      error = null;
      notifyListeners();
    } catch (_) {
      if (!_disposed && revision == _revision) {
        error = 'Impossibile leggere i dati locali.';
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> _hydrateCards(int revision) async {
    final context = _sourceContext;
    if (context == null) return;
    final ids = watches
        .where((w) => w.name.isEmpty || w.image.isEmpty)
        .map((w) => w.id)
        .toList();
    for (var start = 0; start < ids.length; start += 3) {
      if (_disposed || revision != _revision) return;
      await Future.wait(ids.skip(start).take(3).map((id) async {
        try {
          await service.hydrateCard(context, id);
        } catch (_) {
          /* Keep the saved card visible when metadata is offline. */
        }
      }));
      if (_disposed || revision != _revision) return;
      await refresh();
    }
  }

  Future<void> retry() async {
    if (_disposed || checking) return;
    if (wishlist.error != null) {
      wishlist.retry();
      return;
    }
    _signature = null;
    _forceNextSync = true;
    _sync();
    await _syncQueue;
  }

  Future<void> check({bool force = false}) async {
    if (checking || _disposed || !account.session.canBrowse) return;
    final revision = _revision;
    var failed = false;
    checking = true;
    notifyListeners();
    try {
      failed = !await service.run(force: force);
    } catch (_) {
      failed = true;
    } finally {
      if (!_disposed) {
        checking = false;
        await refresh();
        if (failed && !_disposed && revision == _revision) {
          error =
              'Alcuni prezzi non sono disponibili. Riproveremo con una connessione disponibile.';
          notifyListeners();
        }
      }
    }
  }

  Future<void> select(String id, String condition, String language) async {
    try {
      await service.select(id, condition, language);
      await refresh();
      await check();
    } catch (_) {
      if (!_disposed) {
        error = 'Preferenza non salvata.';
        notifyListeners();
      }
    }
  }

  Future<void> dismiss(String id) async {
    try {
      await service.dismiss(id);
      await service.alerts.cancel(WishlistMonitorService.notificationId(id));
      await refresh();
    } catch (_) {
      if (!_disposed) {
        error = 'Impossibile rimuovere l’avviso.';
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelDeferred?.call();
    _timer?.cancel();
    _priceHistory.dispose();
    wishlist.removeListener(_sync);
    account.removeListener(_sync);
    super.dispose();
  }
}

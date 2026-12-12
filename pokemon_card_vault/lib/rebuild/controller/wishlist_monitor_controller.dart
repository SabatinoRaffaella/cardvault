import 'dart:async';
import 'package:flutter/foundation.dart';
import '../model/account.dart';
import '../model/app_notification.dart';
import '../model/wishlist_watch.dart';
import '../service/wishlist_background_service.dart';
import '../service/wishlist_monitor_service.dart';
import '../service/notification_preferences_service.dart';
import 'account_controller.dart';
import 'wishlist_controller.dart';

class WishlistMonitorController extends ChangeNotifier {
  WishlistMonitorController({required this.wishlist, required this.account});
  final WishlistController wishlist;
  final AccountController account;
  final service = WishlistMonitorService();
  List<WishlistWatch> watches = [];
  List<AppNotification> notifications = [];
  String? error;
  bool loading = true, checking = false, _disposed = false, _started = false;
  Timer? _timer;
  Future<void> _syncQueue = Future.value();
  String? _signature;
  int _revision = 0;
  void start() {
    if (_started) return;
    _started = true;
    wishlist.addListener(_sync);
    account.addListener(_sync);
    _sync();
    _timer = Timer.periodic(
        const Duration(seconds: 30), (_) => unawaited(refresh()));
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    try {
      await NotificationPreferencesService().load();
      await WishlistBackgroundService.start();
      await _syncQueue;
      if (!_disposed) await check();
    } catch (_) {
      if (!_disposed) {
        error = 'Monitoraggio non disponibile. Riprova.';
        loading = false;
        notifyListeners();
      }
    }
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
      ++_revision;
      _signature = null;
      watches = [];
      notifications = [];
      loading = true;
      notifyListeners();
      return;
    }
    // Keep an existing membership while a same-user retry is loading, but
    // disable background activity during logout/restoration or account change.
    final activeContext = ready ? context : null;
    final signature = '$activeContext:${(ids.toList()..sort()).join(',')}';
    if (signature == _signature) return;
    _signature = signature;
    final revision = ++_revision;
    watches = [];
    notifications = [];
    loading = true;
    notifyListeners();
    _syncQueue = _syncQueue.catchError((Object _) {}).then((_) async {
      if (_disposed || revision != _revision) return;
      await service.sync(activeContext, ids);
      if (!_disposed && revision == _revision) {
        await refresh();
        unawaited(check());
      }
    }).catchError((Object _) {
      if (!_disposed && revision == _revision) {
        error = 'Impossibile aggiornare il monitoraggio.';
        loading = false;
        notifyListeners();
      }
    });
  }

  Future<void> refresh() async {
    final revision = _revision;
    try {
      final state = await service.store.read();
      if (_disposed || revision != _revision) return;
      final expected = !account.session.canBrowse
          ? null
          : account.session.user?.id ?? 'guest';
      if (state['context'] != expected) return;
      watches = WishlistMonitorService.entries(state)
          .values
          .map((row) => WishlistWatch.fromJson(row as Map))
          .toList();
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
    _timer?.cancel();
    wishlist.removeListener(_sync);
    account.removeListener(_sync);
    super.dispose();
  }
}

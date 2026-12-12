import 'dart:async';
import 'package:flutter/foundation.dart';
import '../service/wishlist_service.dart';

class WishlistController extends ChangeNotifier {
  WishlistController({WishlistService? service})
      : _service = service ?? WishlistService();
  final WishlistService _service;
  StreamSubscription<String?>? _sessions;
  StreamSubscription<Set<String>>? _remote;
  Set<String> _ids = {};
  String? _uid;
  int _generation = 0;
  bool _disposed = false;
  bool loading = true, busy = false;
  String? error;
  bool contains(String id) => _ids.contains(id);
  Set<String> get ids => Set.unmodifiable(_ids);
  String? get userId => _uid;
  void start(Stream<String?> userIds) {
    _sessions ??= userIds.listen(_switchUser);
  }

  void _switchUser(String? uid) {
    final generation = ++_generation;
    _remote?.cancel();
    _uid = uid;
    _ids = {};
    loading = true;
    busy = false;
    error = null;
    notifyListeners();
    if (uid == null) {
      _service.readGuest().then((ids) => _loaded(generation, ids),
          onError: (Object _) => _failed(generation));
    } else {
      _remote = _service.watchUser(uid).listen(
          (ids) => _loaded(generation, ids),
          onError: (Object _) => _failed(generation));
    }
  }

  void _loaded(int generation, Set<String> ids) {
    if (_disposed || generation != _generation) return;
    _ids = ids;
    loading = false;
    error = null;
    notifyListeners();
  }

  void _failed(int generation) {
    if (_disposed || generation != _generation) return;
    loading = false;
    error = 'Impossibile caricare la wishlist.';
    notifyListeners();
  }

  Future<bool> toggle(String id) async {
    if (loading || busy || error != null || id.isEmpty) return false;
    final generation = _generation;
    final selected = !_ids.contains(id);
    busy = true;
    notifyListeners();
    try {
      await _service.setSelected(_uid, id, selected);
      if (_disposed || generation != _generation) return false;
      if (_uid == null) {
        if (selected) {
          _ids.add(id);
        } else {
          _ids.remove(id);
        }
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      if (!_disposed && generation == _generation) {
        busy = false;
        notifyListeners();
      }
    }
  }

  void retry() => _switchUser(_uid);
  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _sessions?.cancel();
    _remote?.cancel();
    super.dispose();
  }
}

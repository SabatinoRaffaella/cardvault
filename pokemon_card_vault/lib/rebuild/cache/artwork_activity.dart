import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import '../provider/cache/cache_file_provider.dart';

enum ArtworkSurface {
  home,
  checkout,
  cart,
  collection,
  wishlist,
  detail,
  other
}

/// Tracks demand until the first decoded frame. URLs are only in-memory keys.
class ArtworkActivity extends ChangeNotifier {
  ArtworkActivity({void Function(Map<String, Object>)? report})
      : _report = report ?? _StallLog.record;
  static final shared = ArtworkActivity();
  final void Function(Map<String, Object>) _report;
  final _pending = <String, Set<ArtworkWatch>>{};
  int _discovery = 0;
  bool _foreground = true;
  int activeDownloads = 0, queuedDownloads = 0, monitorOperations = 0;
  int lastMonitorMs = 0;
  bool get idle =>
      _foreground &&
      _discovery == 0 &&
      _pending.isEmpty &&
      activeDownloads == 0 &&
      queuedDownloads == 0;

  void setForeground(bool foreground) {
    if (_foreground == foreground) return;
    _foreground = foreground;
    for (final watchers in _pending.values) {
      for (final watch in watchers) {
        watch._setRunning(foreground);
      }
    }
    notifyListeners();
  }

  VoidCallback beginDiscovery() {
    _discovery++;
    notifyListeners();
    return () {
      _discovery--;
      notifyListeners();
    };
  }

  ArtworkWatch watch(String key, ArtworkSurface surface,
      {bool selected = false}) {
    final watch = ArtworkWatch._(this, key, surface, selected);
    (_pending[key] ??= {}).add(watch);
    watch._setRunning(_foreground);
    notifyListeners();
    return watch;
  }

  void _finish(ArtworkWatch watch) {
    final watchers = _pending[watch._key];
    watchers?.remove(watch);
    if (watchers?.isEmpty == true) _pending.remove(watch._key);
    notifyListeners();
  }

  int priority(String key) {
    final watchers = _pending[key];
    if (watchers == null) return 0;
    return watchers.any((watch) => watch.selected) ? 2 : 1;
  }

  void stage(String key, String stage) {
    for (final watch in _pending[key] ?? const <ArtworkWatch>{}) {
      watch._stage = stage;
      watch._times[stage] = watch._elapsed.elapsedMilliseconds;
    }
  }

  void downloadsChanged(int active, int queued) {
    activeDownloads = active;
    queuedDownloads = queued;
    notifyListeners();
  }

  /// A quiet frame window lets newly built thumbnails register first.
  /// A deadline is appropriate for signed-in data, never for speculative art.
  VoidCallback whenIdle(VoidCallback run, {Duration? deadline}) {
    Timer? quiet, limit;
    var cancelled = false;
    late VoidCallback reconsider;
    void cancel() {
      cancelled = true;
      quiet?.cancel();
      limit?.cancel();
      removeListener(reconsider);
    }

    void fire() {
      if (cancelled) return;
      cancel();
      run();
    }

    reconsider = () {
      quiet?.cancel();
      if (idle) quiet = Timer(const Duration(milliseconds: 180), fire);
    };
    addListener(reconsider);
    if (deadline != null) limit = Timer(deadline, fire);
    reconsider();
    return cancel;
  }
}

class ArtworkWatch {
  ArtworkWatch._(this._owner, this._key, this.surface, this.selected);
  final ArtworkActivity _owner;
  final String _key;
  final ArtworkSurface surface;
  final bool selected;
  final _elapsed = Stopwatch();
  final _times = <String, int>{};
  Timer? _timer;
  String _stage = 'awaitingImage';
  bool _finished = false, _reported = false;
  static const threshold = Duration(seconds: 5);

  void _setRunning(bool running) {
    _timer?.cancel();
    if (!running) {
      _elapsed.stop();
    } else if (!_reported) {
      _elapsed.start();
      _timer = Timer(threshold - _elapsed.elapsed, _reportStall);
    }
  }

  void _reportStall() {
    if (_reported || _finished) return;
    _reported = true;
    _owner._report({
      'utc': DateTime.now().toUtc().toIso8601String(),
      'surface': surface.name,
      'selected': selected,
      'stage': _stage,
      'elapsedMs': _elapsed.elapsedMilliseconds,
      'milestonesMs': Map.of(_times),
      'active': _owner.activeDownloads,
      'queued': _owner.queuedDownloads,
      'pendingImages': _owner._pending.length,
      'monitorOperations': _owner.monitorOperations,
      'lastMonitorMs': _owner.lastMonitorMs,
    });
  }

  void finish({bool cancelled = false}) {
    if (_finished) return;
    // A blocked UI isolate can deliver a frame before its overdue timer.
    if (!cancelled && _elapsed.elapsed >= threshold) _reportStall();
    _finished = true;
    _elapsed.stop();
    _timer?.cancel();
    _owner._finish(this);
  }
}

abstract final class _StallLog {
  static final _file = CacheFileProvider(fileName: 'artwork-stalls-v1.json');
  static Future<void> _writes = Future.value();
  static void record(Map<String, Object> event) {
    _writes = _writes.then((_) async {
      final raw = await _file.read();
      final events = <dynamic>[];
      if (raw != null) {
        try {
          final saved = jsonDecode(raw);
          if (saved is List) events.addAll(saved.take(49));
        } on FormatException {
          // A partial diagnostic should never block a new one.
        }
      }
      await _file.write(jsonEncode([event, ...events]));
    }).catchError((Object _) {/* Optional, local-only diagnostics. */});
  }
}

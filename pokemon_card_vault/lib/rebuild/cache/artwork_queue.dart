import 'dart:async';
import 'artwork_activity.dart';

/// Admission happens only after a disk miss. A cached image never queues
/// behind a slow network transfer. Re-evaluate visibility at every handoff.
class ArtworkQueue<T> {
  ArtworkQueue(this.activity, {required this.limit});
  final ArtworkActivity activity;
  final int limit;
  final _pending = <String, Future<T>>{};
  final _waiting = <String, Future<void> Function()>{};
  int _running = 0;

  Future<T> request(String key, Future<T> Function() fetch) {
    final existing = _pending[key];
    if (existing != null) return existing;
    final result = Completer<T>();
    _pending[key] = result.future;
    activity.stage(key, 'queued');
    _waiting[key] = () async {
      try {
        result.complete(await fetch());
      } catch (error, stack) {
        result.completeError(error, stack);
      } finally {
        _pending.remove(key);
        _running--;
        _drain();
      }
    };
    _drain();
    return result.future;
  }

  void _drain() {
    while (_running < limit && _waiting.isNotEmpty) {
      final key = _waiting.keys.reduce(
          (a, b) => activity.priority(b) > activity.priority(a) ? b : a);
      final start = _waiting.remove(key)!;
      _running++;
      unawaited(start());
    }
    activity.downloadsChanged(_running, _waiting.length);
  }
}

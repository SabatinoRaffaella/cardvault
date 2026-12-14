import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// SQLite supplies a cross-isolate/process transaction lock only. All monitor
/// data lives in Hive. Dart File.lock on Linux/Android is process-scoped and
/// would not protect two Flutter engines in the same Android process.
class WishlistMonitorProvider {
  static Future<void> _queue = Future.value();
  Future<T> update<T>(T Function(Map<String, dynamic> state) change) {
    final result = Completer<T>();
    _queue = _queue.catchError((Object _) {}).then((_) async {
      Database? guard;
      try {
        final root = await getApplicationSupportDirectory();
        final directory = await Directory('${root.path}/wishlist_monitor')
            .create(recursive: true);
        guard = await openDatabase('${directory.path}/monitor_guard.db',
            singleInstance: false, onConfigure: (db) async {
          // This PRAGMA returns a row. Android execSQL (execute) rejects it
          // with "Queries can be performed using query or rawQuery only".
          await db.rawQuery('PRAGMA busy_timeout = 10000');
        });
        final value = await guard.transaction<T>((transaction) async {
          final box = await Hive.openBox<String>('wishlist_monitor_v1',
              path: directory.path);
          try {
            final saved = box.get('snapshot');
            final state = saved == null
                ? <String, dynamic>{}
                : Map<String, dynamic>.from(jsonDecode(saved) as Map);
            final value = change(state);
            final encoded = jsonEncode(state);
            if (encoded != saved) {
              await box.put('snapshot', encoded);
              await box.flush();
            }
            return value;
          } finally {
            await box.close();
          }
        }, exclusive: true);
        result.complete(value);
      } catch (error, stack) {
        result.completeError(error, stack);
      } finally {
        await guard?.close();
      }
    });
    return result.future;
  }

  Future<Map<String, dynamic>> read() => update((state) => Map.of(state));
}

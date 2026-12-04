import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

class RustNameRanking implements Finalizable {
  RustNameRanking(List<List<Object>> rows) : _rowCount = rows.length {
    if (!Platform.isAndroid) {
      throw UnsupportedError('Rust ranking is packaged for Android.');
    }
    final library = DynamicLibrary.open('libpokoin_suggestion_rank_bench.so');
    final initialize = library.lookupFunction<
        Pointer<Void> Function(Pointer<Uint8>, IntPtr),
        Pointer<Void> Function(Pointer<Uint8>, int)>('pokoin_ranker_new');
    _rank = library.lookupFunction<
        IntPtr Function(
            Pointer<Void>, Pointer<Uint8>, IntPtr, Pointer<Double>, IntPtr),
        int Function(Pointer<Void>, Pointer<Uint8>, int, Pointer<Double>,
            int)>('pokoin_ranker_rank');
    final drop = library.lookup<NativeFunction<Void Function(Pointer<Void>)>>(
        'pokoin_ranker_drop');
    _drop = drop.asFunction<void Function(Pointer<Void>)>();
    _finalizer = NativeFinalizer(drop.cast());
    _handle = _withJson(rows, initialize);
    if (_handle == nullptr) {
      throw StateError('Rust rejected the prepared dictionary.');
    }
    _finalizer.attach(this, _handle, detach: this);
  }

  final int _rowCount;
  late final int Function(
      Pointer<Void>, Pointer<Uint8>, int, Pointer<Double>, int) _rank;
  late final void Function(Pointer<Void>) _drop;
  late final NativeFinalizer _finalizer;
  late Pointer<Void> _handle;

  List<({int index, double distance, bool withinCap, double score})> rank(
      List<int> compact, List<int> alias, int mask, double points, int limit) {
    if (_handle == nullptr) {
      throw StateError('Rust ranker has closed.');
    }
    final capacity = (limit < _rowCount ? limit : _rowCount) * 4;
    if (capacity == 0) return const [];
    final output = calloc<Double>(capacity);
    try {
      final count = _withJson({
        'compact': compact,
        'alias': alias,
        'mods_mask': mask,
        'match_points': points,
        'limit': limit,
      }, (bytes, len) => _rank(_handle, bytes, len, output, capacity));
      if (count < 0 || count * 4 > capacity) {
        throw StateError('Rust could not rank the prepared query.');
      }
      final values = output.asTypedList(count * 4);
      return [
        for (var i = 0; i < values.length; i += 4)
          (
            index: values[i].toInt(),
            distance: values[i + 1],
            withinCap: values[i + 2] != 0,
            score: values[i + 3],
          ),
      ];
    } finally {
      calloc.free(output);
    }
  }

  void close() {
    if (_handle == nullptr) return;
    _finalizer.detach(this);
    _drop(_handle);
    _handle = nullptr;
  }
}

T _withJson<T>(Object input, T Function(Pointer<Uint8>, int) use) {
  final bytes = utf8.encode(jsonEncode(input));
  final buffer = calloc<Uint8>(bytes.length);
  try {
    buffer.asTypedList(bytes.length).setAll(0, bytes);
    return use(buffer, bytes.length);
  } finally {
    calloc.free(buffer);
  }
}

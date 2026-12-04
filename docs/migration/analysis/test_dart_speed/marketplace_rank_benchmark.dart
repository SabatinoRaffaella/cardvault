import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../../model/marketplace_suggestions.dart';

class FirstSuggestionPaint extends SingleChildRenderObjectWidget {
  const FirstSuggestionPaint({required this.onPaint, required super.child});
  final VoidCallback onPaint;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _SuggestionPaint(onPaint);

  @override
  void updateRenderObject(BuildContext context, _SuggestionPaint renderObject) {
    renderObject.callback = onPaint;
  }
}

class _SuggestionPaint extends RenderProxyBox {
  _SuggestionPaint(this.callback);
  VoidCallback callback;
  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    if (size.width > 0 && size.height > 0) callback();
  }
}

typedef TrialResult = ({int? elapsedUs, String rows, bool timedOut});

class _Trial {
  _Trial(this.query);
  final String query;
  final watch = Stopwatch();
  final result = Completer<TrialResult>();
  String? rows;
  bool painted = false;
}

class MarketplaceRankBenchmark {
  _Trial? _active;

  void editing(String query) {
    final trial = _active;
    if (trial?.query == query && !trial!.watch.isRunning) trial.watch.start();
  }

  void suggestions(String query, MarketplaceSuggestionsState state) {
    final trial = _active;
    if (trial == null ||
        !trial.watch.isRunning ||
        trial.query != query ||
        trial.result.isCompleted ||
        state.loading) return;
    if (state.hasError) {
      trial.result.completeError(
          StateError('Suggestion worker failed for this backend'));
      return;
    }
    if (state.items.isEmpty) {
      trial.result.complete((elapsedUs: null, rows: '[]', timedOut: false));
      return;
    }
    trial.rows ??= jsonEncode([
      for (final item in state.items)
        [item.display, item.query, item.kind, item.slug],
    ]);
  }

  void painted() {
    final trial = _active;
    if (trial == null ||
        trial.rows == null ||
        trial.painted ||
        trial.result.isCompleted) return;
    trial.painted = true;
    unawaited(WidgetsBinding.instance.endOfFrame.then((_) {
      if (_active != trial || trial.result.isCompleted) return;
      trial.watch.stop();
      trial.result.complete((
        elapsedUs: trial.watch.elapsedMicroseconds,
        rows: trial.rows!,
        timedOut: false,
      ));
    }));
  }

  Future<void> run({
    required Future<void> Function() ready,
    required void Function(String) updateText,
    required void Function(bool) useRust,
    required bool Function() mounted,
  }) async {
    await ready();
    final input = jsonDecode(await rootBundle
        .loadString('assets/suggest/market-benchmark-queries.json')) as List;
    final queries = [for (final entry in input) entry['q'] as String];
    Future<TrialResult> trial(String query, bool rust) async {
      if (!mounted()) throw StateError('Marketplace was closed');
      updateText('');
      await WidgetsBinding.instance.endOfFrame;
      useRust(rust);
      final pending = _Trial(query);
      _active = pending;
      try {
        updateText(query);
        return await pending.result.future.timeout(const Duration(seconds: 2),
            onTimeout: () {
          if (!pending.watch.isRunning)
            throw StateError('Text edit did not reach Marketplace');
          return (elapsedUs: null, rows: pending.rows ?? '[]', timedOut: true);
        });
      } finally {
        _active = null;
      }
    }

    await trial('pikachu', false);
    await trial('pikachu', true);
    debugPrintSynchronously('POKOIN_MARKET_AB_READY');
    final dartSamples = <int>[];
    final rustSamples = <int>[];
    final pairedSavings = <int>[];
    var mismatches = 0;
    var empty = 0;
    var timeouts = 0;
    for (final (index, query) in queries.indexed) {
      final rustFirst = index.isOdd;
      final first = await trial(query, rustFirst);
      final second = await trial(query, !rustFirst);
      final dart = rustFirst ? second : first;
      final rust = rustFirst ? first : second;
      if (dart.rows != rust.rows) mismatches++;
      if (dart.timedOut || rust.timedOut) {
        timeouts++;
      } else if (dart.elapsedUs != null && rust.elapsedUs != null) {
        dartSamples.add(dart.elapsedUs!);
        rustSamples.add(rust.elapsedUs!);
        pairedSavings.add(dart.elapsedUs! - rust.elapsedUs!);
      } else if (dart.rows == '[]' && rust.rows == '[]') {
        empty++;
      }
      if ((index + 1) % 40 == 0) {
        debugPrintSynchronously('POKOIN_MARKET_AB_PROGRESS ${index + 1}');
      }
    }
    if (dartSamples.isEmpty) throw StateError('No paired visible suggestions');
    Map<String, double> percentiles(List<int> samples) {
      samples.sort();
      double ms(double p) =>
          samples[(p * samples.length).floor().clamp(0, samples.length - 1)] /
          1000;
      return {'p50Ms': ms(.50), 'p95Ms': ms(.95), 'p99Ms': ms(.99)};
    }

    final report = {
      'queries': queries.length,
      'visiblePairs': dartSamples.length,
      'emptyPairs': empty,
      'timeoutPairs': timeouts,
      'mismatches': mismatches,
      'rustFasterPairs': pairedSavings.where((delta) => delta > 0).length,
      'dart': percentiles(dartSamples),
      'rust': percentiles(rustSamples),
      'pairedSavings': percentiles(pairedSavings),
    };
    debugPrintSynchronously('POKOIN_MARKET_AB_RESULT ${jsonEncode(report)}');
    if (mounted()) updateText('');
  }
}

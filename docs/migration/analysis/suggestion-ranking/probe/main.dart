import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pokoin_suggest/pokoin_suggest.dart';

void main() => runApp(const MaterialApp(home: RankingProbe()));

enum Backend { dart, rust }

typedef Measurement = ({String results, int? visibleUs});

class RankingProbe extends StatefulWidget {
  const RankingProbe({super.key});

  @override
  State<RankingProbe> createState() => _RankingProbeState();
}

class _RankingProbeState extends State<RankingProbe> {
  final _text = TextEditingController();
  final _workers = <Backend, SuggestionWorker>{};
  List<LocalSuggestion> _rows = const [];
  Backend _backend = Backend.dart;
  String _status = 'Caricamento dizionario';
  bool _running = false;
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final data = await rootBundle.load('assets/dictionary.pkd1');
      for (final backend in Backend.values) {
        final worker = await SuggestionWorker.start(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
            useRustRanking: backend == Backend.rust);
        if (!mounted) {
          worker.dispose();
          return;
        }
        _workers[backend] = worker;
      }
      if (mounted) setState(() => _status = 'Pronto');
      debugPrintSynchronously('POKOIN_RANK_PHONE_READY');
    } catch (error) {
      _showError(error);
    }
  }

  void _showError(Object error) {
    debugPrintSynchronously('POKOIN_RANK_PHONE_ERROR $error');
    if (mounted) setState(() => _status = 'Errore: $error');
  }

  Future<Measurement?> _onChanged(String query, Backend backend) async {
    final timer = Stopwatch()..start();
    final revision = ++_revision;
    setState(() => _rows = const []);
    final rows = await _workers[backend]!.suggest(query);
    if (!mounted || revision != _revision) return null;
    setState(() => _rows = rows);
    await WidgetsBinding.instance.endOfFrame;
    timer.stop();
    if (!mounted || revision != _revision) return null;
    return (
      visibleUs: rows.isEmpty ? null : timer.elapsedMicroseconds,
      results: jsonEncode([
        for (final row in rows) [row.display, row.query, row.kind, row.slug],
      ]),
    );
  }

  Future<void> _onManualInput(String query) async {
    try {
      final result = await _onChanged(query, _backend);
      final time = result?.visibleUs;
      if (mounted && time != null) {
        setState(() => _status = '${time / 1000} ms');
      }
    } on SuggestionSuperseded {
      // Only the most recent text edit has visible results.
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _compare() async {
    if (_running) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _running = true;
      _status = 'Confronto in corso';
    });
    try {
      final entries =
          jsonDecode(await rootBundle.loadString('assets/queries.json'))
              as List;
      final samples = {for (final backend in Backend.values) backend: <int>[]};
      var nonmatching = 0;
      for (final backend in Backend.values) {
        await _workers[backend]!.suggest('pikachu');
      }
      for (final (index, entry) in entries.indexed) {
        if (!mounted) return;
        final query = entry['q'] as String;
        final results = <Backend, Measurement>{};
        final order = index.isEven ? Backend.values : Backend.values.reversed;
        for (final backend in order) {
          // Give each trial its own clear frame before sending the same edit.
          _text.clear();
          setState(() => _rows = const []);
          await WidgetsBinding.instance.endOfFrame;
          if (!mounted) return;
          _text.text = query;
          final result = await _onChanged(query, backend);
          if (result == null) return;
          results[backend] = result;
        }
        final dart = results[Backend.dart]!;
        final rust = results[Backend.rust]!;
        if (dart.results != rust.results) {
          nonmatching++;
        }
        if (dart.visibleUs != null && rust.visibleUs != null) {
          samples[Backend.dart]!.add(dart.visibleUs!);
          samples[Backend.rust]!.add(rust.visibleUs!);
        }
      }
      final metrics = {
        for (final backend in Backend.values)
          backend: _percentiles(samples[backend]!),
      };
      final report = {
        'queries': entries.length,
        'mismatches': nonmatching,
        'visiblePairs': samples[Backend.dart]!.length,
        for (final backend in Backend.values) backend.name: metrics[backend]!,
      };
      debugPrintSynchronously('POKOIN_RANK_PHONE ${jsonEncode(report)}');
      if (mounted) {
        String format(Backend backend) {
          final values = metrics[backend]!;
          return '${backend.name == 'dart' ? 'Dart' : 'Rust'} · '
              'mediana ${values['p50Ms']!.toStringAsFixed(2)} ms · '
              'p95 ${values['p95Ms']!.toStringAsFixed(2)} ms';
        }

        setState(() => _status =
            '${report['visiblePairs']} confronti, ${report['mismatches']} diversi\n'
                '${format(Backend.dart)}\n${format(Backend.rust)}');
      }
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Map<String, double> _percentiles(List<int> samples) {
    if (samples.isEmpty) throw StateError('Nessun suggerimento misurato.');
    samples.sort();
    double ms(double p) =>
        samples[(p * samples.length).floor().clamp(0, samples.length - 1)] /
        1000;
    return {'p50Ms': ms(.50), 'p95Ms': ms(.95), 'p99Ms': ms(.99)};
  }

  @override
  void dispose() {
    for (final worker in _workers.values) {
      worker.dispose();
    }
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _workers.length == Backend.values.length && !_running;
    return Scaffold(
      appBar: AppBar(title: const Text('Pokoin · Ranking Android')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<Backend>(
              segments: const [
                ButtonSegment(value: Backend.dart, label: Text('Dart')),
                ButtonSegment(value: Backend.rust, label: Text('Rust')),
              ],
              selected: {_backend},
              onSelectionChanged: ready
                  ? (selected) => setState(() => _backend = selected.single)
                  : null,
            ),
            TextField(
              controller: _text,
              enabled: ready,
              onChanged: _onManualInput,
              decoration: const InputDecoration(labelText: 'Cerca una carta'),
            ),
            FilledButton(
              onPressed: ready ? _compare : null,
              child: const Text('Confronta Dart e Rust'),
            ),
            Text(_status),
            for (final row in _rows) ListTile(title: Text(row.display)),
          ],
        ),
      ),
    );
  }
}

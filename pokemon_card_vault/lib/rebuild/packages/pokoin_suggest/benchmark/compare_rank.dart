import 'dart:convert';
import 'dart:io';

import 'package:pokoin_suggest/pokoin_suggest.dart';

// Run from the pokoin_suggest package root.
void main(List<String> args) {
  if (args.length != 2) {
    throw ArgumentError('Expected shared-input and Dart-result file paths.');
  }
  final dictionary = decodePkd1(
      File('../../../../assets/suggest/dictionary.pkd1').readAsBytesSync(),
      expectedContentHash: bundledDictionaryContentHash);
  final ranker = NameRanker(dictionary);
  final column = dictionary.names;
  final cases =
      jsonDecode(File('test/golden/queries.json').readAsStringSync()) as List;
  final texts = cases.map((entry) => entry['q'] as String).toList();
  final queries = texts.map(ranker.prepareNameRanking).toList();
  final rows = [
    for (var row = 0; row < column.length; row++)
      [
        column.compactCodeUnits(row),
        ranker.rankingRowMetadata(row).flags,
        ranker.rankingRowMetadata(row).popularity,
        column.collationRanks[row],
      ],
  ];
  File(args[0]).writeAsStringSync(jsonEncode({
    'rows': rows,
    'queries': [
      for (var i = 0; i < queries.length; i++)
        {
          'text': texts[i],
          'compact': queries[i].compact.codeUnits,
          'alias': queries[i].alias.codeUnits,
          'mods_mask': queries[i].modsMask,
          'match_points': queries[i].matchPoints,
          'limit': queries[i].limit,
        },
    ],
  }));

  // The parity pass also warms up both implementations before timing.
  final rankings = [
    for (final query in queries) snapshot(ranker.rankPreparedNames(query)),
  ];
  final timer = Stopwatch();
  final samples = <double>[];
  var checksum = 0;
  for (var pass = 0; pass < 5; pass++) {
    for (final query in queries) {
      timer
        ..reset()
        ..start();
      final result = ranker.rankPreparedNames(query);
      timer.stop();
      samples.add(timer.elapsedTicks * 1000 / timer.frequency);
      if (result.isNotEmpty) {
        checksum += result.first.index;
      }
    }
  }
  samples.sort();
  double percentile(double p) =>
      samples[(p * samples.length).floor().clamp(0, samples.length - 1)];
  for (var i = 0; i < texts.length; i++) {
    final actual = snapshot(ranker.rankNames(texts[i]));
    if (jsonEncode(actual) != jsonEncode(rankings[i])) {
      throw StateError(
          'The prepared ranking differs for ${jsonEncode(texts[i])}.');
    }
  }
  File(args[1]).writeAsStringSync(jsonEncode({
    'rankings': rankings,
    'samples': samples.length,
    'p50_ms': percentile(.50),
    'p95_ms': percentile(.95),
    'p99_ms': percentile(.99),
    'checksum': checksum,
  }));
}

List<List<Object>> snapshot(List<RankedName> hits) => [
      for (final hit in hits)
        [hit.index, (hit.distance * 2).round(), hit.withinCap],
    ];

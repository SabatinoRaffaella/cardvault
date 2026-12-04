class RustNameRanking {
  RustNameRanking(List<List<Object>> rows) {
    throw UnsupportedError('Rust ranking requires the Android probe library.');
  }

  List<({int index, double distance, bool withinCap, double score})> rank(
      List<int> compact, List<int> alias, int mask, double points, int limit) {
    throw UnsupportedError('Rust ranking requires the Android probe library.');
  }

  void close() {}
}

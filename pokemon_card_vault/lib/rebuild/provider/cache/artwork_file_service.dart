import 'dart:async';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;

/// The same deadline covers the headers and body. Abort the socket as well
/// as completing the caller so a hung transfer cannot keep a download slot.
class ArtworkFileService extends FileService {
  ArtworkFileService(
      {required this.stage, required int limit, http.Client? client})
      : _client = client ?? http.Client() {
    concurrentFetches = limit;
  }
  final http.Client _client;
  final void Function(String, String) stage;
  static const _timeout = Duration(seconds: 15);

  @override
  Future<FileServiceResponse> get(String url,
      {Map<String, String>? headers}) async {
    final abort = Completer<void>();
    final request = http.AbortableRequest('GET', Uri.parse(url),
        abortTrigger: abort.future);
    if (headers != null) request.headers.addAll(headers);
    final elapsed = Stopwatch()..start();
    void cancel() {
      if (!abort.isCompleted) abort.complete();
    }

    stage(url, 'headers');
    try {
      final response = await _client.send(request).timeout(_timeout);
      if (response.statusCode != 200 && response.statusCode != 202) {
        await response.stream.listen(null).cancel();
        return HttpGetResponse(response);
      }
      stage(url, 'transfer');
      return _TimedResponse(response, _timeout - elapsed.elapsed, cancel);
    } catch (_) {
      cancel();
      rethrow;
    }
  }

  void close() => _client.close();
}

class _TimedResponse extends HttpGetResponse {
  _TimedResponse(super.response, this.remaining, this.abort);
  final Duration remaining;
  final void Function() abort;
  @override
  Stream<List<int>> get content async* {
    final timer = Timer(remaining, abort);
    try {
      yield* super.content;
    } finally {
      timer.cancel();
    }
  }
}

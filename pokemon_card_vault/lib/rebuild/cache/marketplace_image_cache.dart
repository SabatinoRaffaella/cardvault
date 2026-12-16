import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;
import '../provider/cache/artwork_file_service.dart';
import 'artwork_activity.dart';
import 'artwork_queue.dart';
import '../provider/cache/image_cache_file_system.dart';
import '../provider/cache/image_cache_repository.dart';

/// Una sola istanza per app. Scarica i file richiesti dai widget visibili.
abstract final class MarketplaceImageCache {
  static const key = 'rebuild-marketplace-images-v1';
  static const maxConcurrentDownloads = 2;
  static const maxBytes = 64 * 1000 * 1000;
  static const maxObjects = 240;
  static const maxAge = Duration(days: 30);
  static final instance = _create();
  static const _network = MethodChannel('pokoin.images/network');

  /// The single optional look-ahead is abandoned if the user moved on
  /// during either the connectivity check or the disk lookup.
  static Future<void> prepareNext(Uri uri, bool Function() current) async {
    final activity = ArtworkActivity.shared;
    if (!activity.idle || !current()) return;
    try {
      final key = uri.toString();
      if (await instance.getFileFromCache(key) != null) return;
      if (await _network.invokeMethod<bool>('unmetered') != true) return;
      if (!current() || !activity.idle) return;
      await instance.prefetch(key, current);
    } catch (_) {
      // The visible card will make its own normal request if needed.
    }
  }

  /// Prime the same cache entries the thumbnail widgets will use. A miss
  /// leaves downloading to the widget when its thumbnail becomes visible.
  static Future<void> warmUpCachedThumbnails(Iterable<Uri> urls) async {
    await Future.wait(urls.map((url) async {
      try {
        await instance.getFileFromCache(url.toString());
      } catch (_) {
        // The visible thumbnail can still use the normal loading path.
      }
    }));
  }

  static _ArtworkCache _create() {
    final files = ImageCacheFileSystem();
    final repository = ImageCacheRepository(
        databaseName: key,
        fileSystem: files,
        maxBytes: maxBytes,
        maxObjects: maxObjects,
        maxAge: maxAge);
    final fileservice = ArtworkFileService(
        stage: ArtworkActivity.shared.stage, limit: maxConcurrentDownloads);
    final manager = _ArtworkCache(
        Config(key,
            stalePeriod: maxAge,
            maxNrOfCacheObjects: maxObjects,
            repo: repository,
            fileService: fileservice,
            fileSystem: files),
        fileservice);
    repository.onEvicted = manager.store.emptyMemoryCache;
    return manager;
  }
}

class _ArtworkCache extends CacheManager {
  _ArtworkCache(super.config, this._service);
  final ArtworkFileService _service;
  final _activity = ArtworkActivity.shared;
  final _downloads = ArtworkQueue<FileInfo>(ArtworkActivity.shared,
      limit: MarketplaceImageCache.maxConcurrentDownloads);

  Future<void> prefetch(String url, bool Function() current) async {
    if (!current() || !_activity.idle) return;
    await _downloads.request(url, () => downloadFile(url));
  }

  @override
  Stream<FileResponse> getFileStream(String url,
      {String? key,
      Map<String, String>? headers,
      bool withProgress = false}) async* {
    final id = key ?? url;
    _activity.stage(id, 'cacheLookup');
    final hit = await getFileFromCache(id);
    if (hit != null) {
      _activity.stage(id, 'diskReadOrDecode');
      yield hit;
      if (hit.validTill.isAfter(DateTime.now())) return;
    }
    try {
      final file = await _downloads.request(id, () async {
        try {
          return await downloadFile(url, key: id, authHeaders: headers);
        } catch (e) {
          final transient = e is TimeoutException ||
              e is SocketException ||
              e is http.ClientException ||
              (e is HttpExceptionWithStatus && e.statusCode >= 500);
          if (!transient || _activity.priority(id) == 0) rethrow;
          _activity.stage(id, 'retry');
          await Future<void>.delayed(const Duration(milliseconds: 350));
          if (_activity.priority(id) == 0) rethrow;
          return downloadFile(url, key: id, authHeaders: headers);
        }
      });
      _activity.stage(id, 'downloadedOrDecoding');
      yield file;
    } catch (e) {
      if (hit == null) rethrow;
      if (e is HttpExceptionWithStatus && e.statusCode == 404) {
        await removeFile(id);
        rethrow;
      }
      // A stale local image stays usable when a refresh is offline.
    }
  }

  @override
  Future<void> dispose() async {
    _service.close();
    await super.dispose();
  }
}

import 'package:flutter_cache_manager/flutter_cache_manager.dart';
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

  static CacheManager _create() {
    final files = ImageCacheFileSystem();
    final repository = ImageCacheRepository(
        databaseName: key,
        fileSystem: files,
        maxBytes: maxBytes,
        maxObjects: maxObjects,
        maxAge: maxAge);
    final manager = CacheManager(Config(key,
        stalePeriod: maxAge,
        maxNrOfCacheObjects: maxObjects,
        repo: repository,
        fileService: HttpFileService()
          ..concurrentFetches = maxConcurrentDownloads,
        fileSystem: files));
    repository.onEvicted = manager.store.emptyMemoryCache;
    return manager;
  }
}

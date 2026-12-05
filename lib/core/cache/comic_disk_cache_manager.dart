import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:mekuru/core/cache/disk_cache_bucket.dart';
import 'package:mekuru/core/cache/i_comic_cache_manager.dart';

/// 新一代雙分池磁碟快取管理器 (`v4`)：
/// - `covers/` (50MB)：書庫與詳情頁封面，永不被閱讀頁擠掉。
/// - `pages/` (300MB)：漫畫內頁，採持久化 Manifest + 背景 Isolate LRU 淘汰。
/// - 啟動時自動於背景 Isolate 物理刪除廢棄的舊版 `mekuru_image_cache_v3` 目錄。
class ComicDiskCacheManager implements IComicCacheManager {
  static const String _rootSubDirectory = 'mekuru_image_cache_v4';
  static const String _legacyV3SubDirectory = 'mekuru_image_cache_v3';
  static ComicDiskCacheManager? _instance;

  static ComicDiskCacheManager get instance {
    _instance ??= ComicDiskCacheManager();
    return _instance!;
  }

  final Directory? _overrideRootDir;
  final Directory? _overrideLegacyV3Dir;
  late final DiskCacheBucket _coverBucket;
  late final DiskCacheBucket _pageBucket;

  Future<Directory>? _rootDirFuture;
  bool _legacyCleaned = false;

  ComicDiskCacheManager({
    Directory? baseDir,
    Directory? legacyV3Dir,
    int maxCoverBytes = 50 * 1024 * 1024,
    int maxPageBytes = 300 * 1024 * 1024,
  })  : _overrideRootDir = baseDir,
        _overrideLegacyV3Dir = legacyV3Dir {
    _coverBucket = DiskCacheBucket(
      resolveDir: () async {
        final root = await _getRootDirectory();
        return Directory('${root.path}/covers');
      },
      maxBytes: maxCoverBytes,
    );
    _pageBucket = DiskCacheBucket(
      resolveDir: () async {
        final root = await _getRootDirectory();
        return Directory('${root.path}/pages');
      },
      maxBytes: maxPageBytes,
    );
  }

  Future<Directory> _getRootDirectory() {
    return _rootDirFuture ??= _initRootDirectory();
  }

  Future<Directory> _initRootDirectory() async {
    final Directory root;
    String? legacyV3Path;

    if (_overrideRootDir != null) {
      root = _overrideRootDir;
      legacyV3Path = _overrideLegacyV3Dir?.path;
    } else {
      final tempDir = await getTemporaryDirectory();
      root = Directory('${tempDir.path}/$_rootSubDirectory');
      legacyV3Path = '${tempDir.path}/$_legacyV3SubDirectory';
    }

    if (!await root.exists()) {
      await root.create(recursive: true);
    }

    if (!_legacyCleaned && legacyV3Path != null) {
      _legacyCleaned = true;
      final pathToDelete = legacyV3Path;
      unawaited(Isolate.run(() {
        try {
          final legacyDir = Directory(pathToDelete);
          if (legacyDir.existsSync()) {
            legacyDir.deleteSync(recursive: true);
          }
        } catch (_) {}
      }));
    }

    return root;
  }

  DiskCacheBucket _bucketFor(CacheCategory category) {
    return category == CacheCategory.cover ? _coverBucket : _pageBucket;
  }

  @override
  String getCacheKey(String providerId, String url) {
    return md5.convert(utf8.encode('$providerId:$url')).toString();
  }

  @override
  Future<bool> isCached(
    String providerId,
    String url, {
    CacheCategory category = CacheCategory.page,
  }) {
    return _bucketFor(category).isCached(getCacheKey(providerId, url));
  }

  @override
  Future<File?> getCachedFile(
    String providerId,
    String url, {
    CacheCategory category = CacheCategory.page,
  }) {
    return _bucketFor(category).getFile(getCacheKey(providerId, url));
  }

  @override
  Future<Uint8List?> getCachedBytes(
    String providerId,
    String url, {
    CacheCategory category = CacheCategory.page,
  }) {
    return _bucketFor(category).getBytes(getCacheKey(providerId, url));
  }

  @override
  Future<File> putBytes(
    String providerId,
    String url,
    Uint8List bytes, {
    CacheCategory category = CacheCategory.page,
  }) {
    return _bucketFor(category).putBytes(getCacheKey(providerId, url), bytes);
  }

  @override
  Future<void> remove(
    String providerId,
    String url, {
    CacheCategory category = CacheCategory.page,
  }) {
    return _bucketFor(category).remove(getCacheKey(providerId, url));
  }

  @override
  Future<void> clearAll() async {
    await _coverBucket.clear();
    await _pageBucket.clear();
  }

  /// 立即將兩個分區的 Manifest 索引寫回磁碟（供測試或優雅結束使用）。
  Future<void> flushManifests() async {
    await _coverBucket.flushManifest();
    await _pageBucket.flushManifest();
  }
}

final comicCacheManagerProvider = Provider<IComicCacheManager>((ref) {
  return ComicDiskCacheManager.instance;
});

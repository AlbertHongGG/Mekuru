import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/cache/comic_disk_cache_manager.dart';
import 'package:mekuru/core/cache/i_comic_cache_manager.dart';

void main() {
  late Directory rootDir;
  late Directory legacyV3Dir;

  setUp(() async {
    rootDir = await Directory.systemTemp.createTemp('mekuru_v4_cache_test_');
    legacyV3Dir =
        await Directory.systemTemp.createTemp('mekuru_v3_legacy_test_');
  });

  tearDown(() async {
    if (await rootDir.exists()) {
      await rootDir.delete(recursive: true);
    }
    if (await legacyV3Dir.exists()) {
      await legacyV3Dir.delete(recursive: true);
    }
  });

  test('persists manifest.json and reloads without directory scan', () async {
    final cache1 = ComicDiskCacheManager(
      baseDir: rootDir,
      legacyV3Dir: legacyV3Dir,
    );
    final bytes = Uint8List.fromList(List.filled(150, 7));
    await cache1.putBytes('p1', 'https://example.com/1.jpg', bytes);
    await cache1.flushManifests();

    // New instance simulates cold app restart
    final cache2 = ComicDiskCacheManager(baseDir: rootDir);
    expect(await cache2.isCached('p1', 'https://example.com/1.jpg'), isTrue);
    expect(
        await cache2.isCached('p1', 'https://example.com/missing.jpg'), isFalse);

    final loaded =
        await cache2.getCachedBytes('p1', 'https://example.com/1.jpg');
    expect(loaded, isNotNull);
    expect(loaded!.length, 150);
  });

  test('separates cover and page buckets so page eviction never affects covers',
      () async {
    final cache = ComicDiskCacheManager(
      baseDir: rootDir,
      maxCoverBytes: 500,
      maxPageBytes: 450,
    );

    final coverBytes = Uint8List.fromList(List.filled(200, 9));
    await cache.putBytes(
      'p1',
      'https://example.com/cover.jpg',
      coverBytes,
      category: CacheCategory.cover,
    );

    // Overflow page bucket (200 * 3 = 600 > 450)
    await cache.putBytes(
        'p1', 'https://example.com/p1.jpg', Uint8List.fromList(List.filled(200, 1)));
    await cache.putBytes(
        'p1', 'https://example.com/p2.jpg', Uint8List.fromList(List.filled(200, 2)));
    await cache.putBytes(
        'p1', 'https://example.com/p3.jpg', Uint8List.fromList(List.filled(200, 3)));

    await Future.delayed(const Duration(milliseconds: 80));

    // Oldest page evicted, newest page kept
    expect(await cache.isCached('p1', 'https://example.com/p1.jpg'), isFalse);
    expect(await cache.isCached('p1', 'https://example.com/p3.jpg'), isTrue);

    // Cover bucket untouched!
    expect(
      await cache.isCached(
        'p1',
        'https://example.com/cover.jpg',
        category: CacheCategory.cover,
      ),
      isTrue,
    );
  });

  test('deletes obsolete legacy v3 cache directory in background on init',
      () async {
    final staleFile = File('${legacyV3Dir.path}/stale_item');
    await staleFile.writeAsBytes(List.filled(150, 5));
    expect(await legacyV3Dir.exists(), isTrue);

    final cache = ComicDiskCacheManager(
      baseDir: rootDir,
      legacyV3Dir: legacyV3Dir,
    );
    await cache.putBytes(
        'p1', 'https://example.com/new.jpg', Uint8List.fromList(List.filled(150, 1)));

    await Future.delayed(const Duration(milliseconds: 100));
    expect(await legacyV3Dir.exists(), isFalse);
  });
}

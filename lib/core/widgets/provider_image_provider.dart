import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mekuru/core/cache/comic_image_pipeline.dart';
import 'package:mekuru/core/cache/i_comic_cache_manager.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';

/// 自訂 [ImageProvider]，將載入、快取去重與降採樣解碼委派給 [ComicImagePipeline]。
class ProviderImageProvider extends ImageProvider<ProviderImageProvider> {
  final String url;
  final IComicProvider provider;
  final ComicImagePipeline pipeline;
  final int? targetWidth;
  final CacheCategory category;

  ProviderImageProvider(
    this.url,
    this.provider, {
    this.targetWidth,
    this.category = CacheCategory.page,
    bool useCache = true,
    IComicCacheManager? cacheManager,
    ComicImagePipeline? pipeline,
  }) : pipeline = pipeline ??
            (cacheManager != null
                ? ComicImagePipeline(cacheManager: cacheManager)
                : ComicImagePipeline.instance);

  @override
  Future<ProviderImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<ProviderImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
      ProviderImageProvider key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: 1.0,
      informationCollector: () => <DiagnosticsNode>[
        DiagnosticsProperty<ImageProvider>('Image provider', this),
        DiagnosticsProperty<ProviderImageProvider>('Image key', key),
      ],
    );
  }

  Future<ui.Codec> _loadAsync(
      ProviderImageProvider key, ImageDecoderCallback decode) async {
    assert(key == this);

    final bytes = await pipeline.getImageBytes(
      provider: key.provider,
      url: key.url,
      category: key.category,
    );

    final ui.TargetImageSizeCallback? targetSizeCallback = key.targetWidth != null
        ? (int intrinsicWidth, int intrinsicHeight) {
            if (intrinsicWidth <= key.targetWidth! || key.targetWidth! <= 0) {
              return ui.TargetImageSize(
                width: intrinsicWidth,
                height: intrinsicHeight,
              );
            }
            return ui.TargetImageSize(width: key.targetWidth);
          }
        : null;

    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      return await decode(buffer, getTargetSize: targetSizeCallback);
    } catch (e) {
      final freshBytes = await pipeline.purgeAndRefetch(
        provider: key.provider,
        url: key.url,
        category: key.category,
      );
      final buffer = await ui.ImmutableBuffer.fromUint8List(freshBytes);
      return await decode(buffer, getTargetSize: targetSizeCallback);
    }
  }

  @override
  bool operator ==(Object other) {
    if (other.runtimeType != runtimeType) return false;
    return other is ProviderImageProvider &&
        other.url == url &&
        other.targetWidth == targetWidth &&
        other.category == category &&
        other.provider.providerId == provider.providerId;
  }

  @override
  int get hashCode =>
      Object.hash(url, targetWidth, category, provider.providerId);

  static Future<void> preload(
    String url,
    IComicProvider provider, {
    ComicImagePipeline? pipeline,
    int? targetWidth,
  }) async {
    final pipe = pipeline ?? ComicImagePipeline.instance;
    await pipe.preloadImage(
      provider: provider,
      url: url,
      targetWidth: targetWidth,
    );
  }
}

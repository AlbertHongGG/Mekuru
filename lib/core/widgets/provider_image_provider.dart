import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/cache/comic_image_pipeline.dart';
import 'package:mekuru/core/cache/i_comic_cache_manager.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';

/// 供封面與一般介面使用的自訂 [ImageProvider]，委派給 [ComicImagePipeline] 取得原始位元組並進行解碼。
class ProviderImageProvider extends ImageProvider<ProviderImageProvider> {
  final String url;
  final IComicProvider provider;
  final ComicImagePipeline pipeline;
  final int? targetWidth;
  final CacheCategory category;

  const ProviderImageProvider(
    this.url,
    this.provider, {
    required this.pipeline,
    this.targetWidth,
    this.category = CacheCategory.cover,
  });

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
}

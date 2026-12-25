import 'package:extended_image/extended_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/cache/comic_image_pipeline.dart';
import 'package:mekuru/core/cache/i_comic_cache_manager.dart';
import 'package:mekuru/core/widgets/provider_image_provider.dart';
import 'package:mekuru/features/comic/data/sources/i_comic_provider.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';

class ComicImage extends ConsumerWidget {
  final String imageUrl;
  final String? providerId;
  final BoxFit fit;
  final double? width;
  final double? height;
  final int? targetDecodeWidth;
  final CacheCategory category;
  final Widget? Function(ExtendedImageState)? loadStateChanged;

  const ComicImage({
    super.key,
    required this.imageUrl,
    this.providerId,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.targetDecodeWidth,
    this.category = CacheCategory.cover,
    this.loadStateChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    IComicProvider? provider;

    if (providerId != null) {
      try {
        final registry = ref.watch(providerRegistryProvider);
        provider = registry.getProvider(providerId!);
      } catch (_) {
        // Fallback
      }
    }

    if (provider != null) {
      final pipeline = ref.watch(comicImagePipelineProvider);
      return ExtendedImage(
        image: ProviderImageProvider(
          imageUrl,
          provider,
          pipeline: pipeline,
          targetWidth: targetDecodeWidth,
          category: category,
        ),
        width: width,
        height: height,
        fit: fit,
        clearMemoryCacheIfFailed: true,
        loadStateChanged: loadStateChanged ?? _defaultLoadStateChanged,
      );
    }

    return ExtendedImage.network(
      imageUrl,
      width: width,
      height: height,
      fit: fit,
      cache: true,
      clearMemoryCacheIfFailed: true,
      loadStateChanged: loadStateChanged ?? _defaultLoadStateChanged,
    );
  }

  Widget? _defaultLoadStateChanged(ExtendedImageState state) {
    switch (state.extendedImageLoadState) {
      case LoadState.loading:
        return const Center(
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      case LoadState.completed:
        return null;
      case LoadState.failed:
        debugPrint('ComicImage Failed to load: $imageUrl');
        return const Center(
          child: Icon(Icons.broken_image_rounded, color: Colors.grey, size: 32),
        );
    }
  }
}

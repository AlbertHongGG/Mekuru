import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:mekuru/core/cache/comic_image_pipeline.dart';
import 'package:mekuru/core/cache/i_comic_cache_manager.dart';
import 'package:mekuru/core/widgets/comic_image.dart';
import 'package:mekuru/features/viewer/presentation/widgets/webtoon_image_placeholder.dart';

/// 純圖片渲染元件，負責顯示單頁漫畫並回報真實高度或載入失敗狀態。
/// 不處理導覽列開關手勢（由外層閱讀區統一承接）。
class ViewerImageTile extends StatelessWidget {
  final Key? itemKey;
  final int index;
  final String imageUrl;
  final String providerId;
  final double screenWidth;
  final double? estimatedHeight;
  final void Function(int index, double actualHeight)? onImageResolved;
  final void Function(int index)? onImageFailed;

  const ViewerImageTile({
    super.key,
    this.itemKey,
    required this.index,
    required this.imageUrl,
    required this.providerId,
    required this.screenWidth,
    this.estimatedHeight,
    this.onImageResolved,
    this.onImageFailed,
  });

  @override
  Widget build(BuildContext context) {
    final placeholderHeight =
        estimatedHeight ?? (screenWidth > 0 ? screenWidth * 1.5 : 600.0);

    final targetDecodeWidth = ComicImagePipeline.computeTargetDecodeWidth(
      screenWidth,
      MediaQuery.devicePixelRatioOf(context),
    );

    return Container(
      key: itemKey,
      width: double.infinity,
      color: Colors.transparent,
      child: ComicImage(
        imageUrl: imageUrl,
        providerId: providerId,
        fit: BoxFit.fitWidth,
        targetDecodeWidth: targetDecodeWidth,
        category: CacheCategory.page,
        loadStateChanged: (ExtendedImageState imgState) {
          switch (imgState.extendedImageLoadState) {
            case LoadState.loading:
              return SizedBox(
                height: placeholderHeight,
                child: WebtoonImagePlaceholder(index: index),
              );

            case LoadState.completed:
              final imgInfo = imgState.extendedImageInfo;
              if (imgInfo != null && screenWidth > 0) {
                final image = imgInfo.image;
                final actualHeight =
                    screenWidth * (image.height / image.width);
                onImageResolved?.call(index, actualHeight);
              }
              return null;

            case LoadState.failed:
              onImageFailed?.call(index);
              return SizedBox(
                height: placeholderHeight,
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.broken_image,
                          color: Colors.white54, size: 48),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => imgState.reLoadImage(),
                        child: const Text('點擊重新載入',
                            style: TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                ),
              );
          }
        },
      ),
    );
  }
}

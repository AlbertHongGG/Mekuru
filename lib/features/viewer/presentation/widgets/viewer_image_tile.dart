import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:mekuru/features/viewer/domain/services/viewer_image_session.dart';
import 'package:mekuru/features/viewer/presentation/widgets/webtoon_image_placeholder.dart';

enum _TileLoadState { loading, completed, failed }

/// 純閱讀器圖片渲染元件，直接訂閱章節級 [ViewerPageImageLoader] 的 [ImageStreamCompleter]。
///
/// 特色：
/// 1. 不經由 `ExtendedImage` / `ScrollAwareImageProvider`，預熱完成的頁面於首幀即同步渲染（0ms 零轉圈）。
/// 2. 安全管理自身持有的 [ImageInfo] 參考計數，避免繪製中釋放或 GPU 記憶體洩漏。
/// 3. 不處理導覽列開關手勢（由外層閱讀區統一承接）。
class ViewerImageTile extends StatefulWidget {
  final Key? itemKey;
  final int index;
  final ViewerPageImageLoader imageLoader;
  final double screenWidth;
  final double? estimatedHeight;
  final void Function(int index, double actualHeight)? onImageResolved;
  final void Function(int index)? onImageFailed;

  const ViewerImageTile({
    super.key,
    this.itemKey,
    required this.index,
    required this.imageLoader,
    required this.screenWidth,
    this.estimatedHeight,
    this.onImageResolved,
    this.onImageFailed,
  });

  @override
  State<ViewerImageTile> createState() => _ViewerImageTileState();
}

class _ViewerImageTileState extends State<ViewerImageTile> {
  ImageStreamCompleter? _completer;
  ImageStreamListener? _listener;
  ImageInfo? _imageInfo;
  _TileLoadState _loadState = _TileLoadState.loading;
  bool _isSubscribing = false;

  @override
  void initState() {
    super.initState();
    _subscribe(widget.imageLoader.watchPage(widget.index));
  }

  @override
  void didUpdateWidget(covariant ViewerImageTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index ||
        oldWidget.imageLoader != widget.imageLoader) {
      _subscribe(widget.imageLoader.watchPage(widget.index));
    }
  }

  void _subscribe(ImageStreamCompleter newCompleter) {
    if (_completer == newCompleter && _listener != null) return;

    _detachListener();
    _replaceImageInfo(null);
    _loadState = _TileLoadState.loading;
    _completer = newCompleter;

    final listener = ImageStreamListener(
      _handleImage,
      onError: _handleError,
    );
    _listener = listener;

    _isSubscribing = true;
    try {
      newCompleter.addListener(listener);
    } finally {
      _isSubscribing = false;
    }
  }

  void _detachListener() {
    if (_completer != null && _listener != null) {
      _completer!.removeListener(_listener!);
    }
    _completer = null;
    _listener = null;
  }

  void _handleImage(ImageInfo imageInfo, bool synchronousCall) {
    _replaceImageInfo(imageInfo);
    _loadState = _TileLoadState.completed;

    if (widget.screenWidth > 0 && imageInfo.image.width > 0) {
      final actualHeight =
          widget.screenWidth * (imageInfo.image.height / imageInfo.image.width);
      widget.onImageResolved?.call(widget.index, actualHeight);
    }

    if (!_isSubscribing && mounted) {
      setState(() {});
    }
  }

  void _handleError(Object exception, StackTrace? stackTrace) {
    _replaceImageInfo(null);
    _loadState = _TileLoadState.failed;
    widget.onImageFailed?.call(widget.index);

    if (!_isSubscribing && mounted) {
      setState(() {});
    }
  }

  void _handleRetry() {
    _subscribe(widget.imageLoader.retryPage(widget.index));
    if (mounted) {
      setState(() {});
    }
  }

  void _replaceImageInfo(ImageInfo? nextInfo) {
    final oldInfo = _imageInfo;
    _imageInfo = nextInfo;
    if (oldInfo != null) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        oldInfo.dispose();
      });
    }
  }

  @override
  void dispose() {
    _detachListener();
    _imageInfo?.dispose();
    _imageInfo = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final placeholderHeight = widget.estimatedHeight ??
        (widget.screenWidth > 0 ? widget.screenWidth * 1.5 : 600.0);

    Widget child;
    switch (_loadState) {
      case _TileLoadState.loading:
        child = SizedBox(
          height: placeholderHeight,
          child: WebtoonImagePlaceholder(index: widget.index),
        );

      case _TileLoadState.completed:
        child = RawImage(
          image: _imageInfo?.image,
          scale: _imageInfo?.scale ?? 1.0,
          fit: BoxFit.fitWidth,
          width: double.infinity,
          filterQuality: FilterQuality.low,
        );

      case _TileLoadState.failed:
        child = SizedBox(
          height: placeholderHeight,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.broken_image, color: Colors.white54, size: 48),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _handleRetry,
                  child: const Text(
                    '點擊重新載入',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        );
    }

    return Container(
      key: widget.itemKey,
      width: double.infinity,
      color: Colors.transparent,
      child: child,
    );
  }
}

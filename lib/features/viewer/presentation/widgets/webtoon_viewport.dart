import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/viewer/domain/models/reading_position.dart';
import 'package:mekuru/features/viewer/domain/services/viewer_image_session.dart';
import 'package:mekuru/features/viewer/presentation/coordinators/viewer_scroll_controller.dart';
import 'package:mekuru/features/viewer/presentation/coordinators/viewer_scroll_tracker.dart';
import 'package:mekuru/features/viewer/presentation/widgets/viewer_image_tile.dart';
import 'package:mekuru/features/viewer/presentation/widgets/viewer_viewport_plan.dart';

/// 供外部（例如切換章節前）觸發即時存檔的輕量控制器
class WebtoonViewportController {
  VoidCallback? _saveNowCallback;

  void saveNow() {
    _saveNowCallback?.call();
  }

  void _attach(VoidCallback callback) {
    _saveNowCallback = callback;
  }

  void _detach() {
    _saveNowCallback = null;
  }
}

typedef WebtoonTileBuilder = Widget Function(
  BuildContext context,
  int index,
  Key itemKey,
  double screenWidth,
  double? estimatedHeight,
  void Function(int index, double actualHeight) onImageResolved,
  void Function(int index) onImageFailed,
);

/// 封裝長條漫畫雙向錨點捲動容器、頁高快取與零死鎖進度恢復狀態機。
class WebtoonViewport extends StatefulWidget {
  final List<ComicPage> pages;
  final ViewerPageImageLoader? imageLoader;
  final ReadingPosition initialPosition;
  final void Function(int visibleIndex) onVisibleIndexChanged;
  final void Function(ReadingPosition position) onSaveProgress;
  final void Function(int index, double height)? onPageHeightMeasured;
  final VoidCallback? onScrollBraked;
  final WebtoonViewportController? controller;
  final Duration restoreTimeout;
  final WebtoonTileBuilder? tileBuilder;

  const WebtoonViewport({
    super.key,
    required this.pages,
    this.imageLoader,
    required this.initialPosition,
    required this.onVisibleIndexChanged,
    required this.onSaveProgress,
    this.onPageHeightMeasured,
    this.onScrollBraked,
    this.controller,
    this.restoreTimeout = const Duration(seconds: 4),
    this.tileBuilder,
  }) : assert(
          imageLoader != null || tileBuilder != null,
          'Either imageLoader or tileBuilder must be provided.',
        );

  @override
  State<WebtoonViewport> createState() => _WebtoonViewportState();
}

class _WebtoonViewportState extends State<WebtoonViewport> {
  final ValueKey<String> _centerKey = const ValueKey('webtoon_center_sliver');
  final Map<int, GlobalKey> _activeKeys = {};
  final Map<int, double> _pageHeights = {};

  late ViewerViewportPlan _plan;
  late ViewerScrollController _scrollController;
  late ViewerScrollTracker _scrollTracker;

  bool _isRestoring = false;
  Timer? _restoreTimeoutTimer;

  @override
  void initState() {
    super.initState();
    _plan = ViewerViewportPlan.resolve(
      totalPages: widget.pages.length,
      initialPosition: widget.initialPosition,
    );
    _isRestoring = _plan.needsDeferredOffsetJump;

    _scrollController = ViewerScrollController(
      onScrollBraked: widget.onScrollBraked,
    );
    _scrollTracker = ViewerScrollTracker(
      scrollController: _scrollController,
      activeKeys: _activeKeys,
      getTotalPages: () => widget.pages.length,
      onVisibleIndexChanged: widget.onVisibleIndexChanged,
      onSaveProgress: widget.onSaveProgress,
      initialPosition: widget.initialPosition.clampedTo(widget.pages.length),
    );
    _scrollTracker.setTrackingEnabled(!_isRestoring);
    _scrollController.addListener(_onScroll);
    widget.controller?._attach(_scrollTracker.saveNow);

    if (_isRestoring) {
      _restoreTimeoutTimer = Timer(widget.restoreTimeout, _finishRestoration);
    }
  }

  void _onScroll() {
    _scrollTracker.onScroll();
  }

  void _finishRestoration() {
    _restoreTimeoutTimer?.cancel();
    _restoreTimeoutTimer = null;
    if (!mounted) return;
    if (_isRestoring) {
      setState(() {
        _isRestoring = false;
      });
    }
    _scrollTracker.setTrackingEnabled(true);
  }

  void _handleImageResolved(int index, double actualHeight) {
    final prevHeight = _pageHeights[index];
    if (prevHeight != actualHeight) {
      _pageHeights[index] = actualHeight;
      widget.onPageHeightMeasured?.call(index, actualHeight);
    }

    // 幾何邊界校正：若以 topAnchored 落在最後一頁，但最後一頁高度小於螢幕高度（且前面還有頁）
    // 自動切換為 bottomAnchored，確保底端貼齊螢幕底端，不會出現底部黑塊。
    if (_plan.mode == ViewportAnchorMode.topAnchored &&
        index == widget.pages.length - 1 &&
        _plan.anchorIndex == index &&
        _plan.anchorIndex > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.hasClients) return;
        final viewportHeight = _scrollController.position.viewportDimension;
        if (actualHeight < viewportHeight) {
          setState(() {
            _plan = _plan.copyWithMode(ViewportAnchorMode.bottomAnchored);
            _isRestoring = false;
          });
          _restoreTimeoutTimer?.cancel();
          _scrollTracker.setTrackingEnabled(true);
        }
      });
    }

    if (_isRestoring && index == _plan.anchorIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_isRestoring) return;
        if (_scrollController.hasClients) {
          final targetPixels = (actualHeight * _plan.targetOffsetRatio)
              .clamp(0.0, _scrollController.position.maxScrollExtent);
          if (targetPixels > 0) {
            _scrollController.jumpTo(targetPixels);
          }
        }
        _finishRestoration();
      });
    }
  }

  void _handleImageFailed(int index) {
    if (_isRestoring && index == _plan.anchorIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _finishRestoration();
      });
    }
  }

  @override
  void dispose() {
    widget.controller?._detach();
    _restoreTimeoutTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollTracker.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;

    return Stack(
      children: [
        CustomScrollView(
          controller: _scrollController,
          // ignore: deprecated_member_use
          cacheExtent: 800.0,
          physics: const ClampingScrollPhysics(),
          anchor: _plan.viewportAnchor,
          center: _plan.usesCenterSliver ? _centerKey : null,
          slivers: [
            if (_plan.reverseItemCount > 0)
              SliverList.builder(
                itemCount: _plan.reverseItemCount,
                itemBuilder: (context, listIdx) {
                  final pageIdx = _plan.reverseItemToPageIndex(listIdx);
                  return _buildTile(context, pageIdx, screenWidth);
                },
              ),
            if (_plan.mode == ViewportAnchorMode.bottomAnchored)
              SliverToBoxAdapter(
                key: _centerKey,
                child: const SizedBox.shrink(),
              )
            else if (_plan.forwardItemCount > 0)
              SliverList.builder(
                key: _plan.usesCenterSliver ? _centerKey : null,
                itemCount: _plan.forwardItemCount,
                itemBuilder: (context, listIdx) {
                  final pageIdx = _plan.forwardItemToPageIndex(listIdx);
                  return _buildTile(context, pageIdx, screenWidth);
                },
              ),
          ],
        ),
        if (_isRestoring)
          Container(
            color: Colors.black,
            child: const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          ),
      ],
    );
  }

  Widget _buildTile(BuildContext context, int pageIdx, double screenWidth) {
    final itemKey = _activeKeys.putIfAbsent(pageIdx, () => GlobalKey());
    double? estimatedHeight = _pageHeights[pageIdx];
    if (estimatedHeight == null && screenWidth > 0) {
      final ratio = widget.imageLoader?.getKnownAspectRatio(pageIdx);
      if (ratio != null && ratio > 0) {
        estimatedHeight = screenWidth * ratio;
      }
    }

    if (widget.tileBuilder != null) {
      return KeyedSubtree(
        key: ValueKey('page_$pageIdx'),
        child: widget.tileBuilder!(
          context,
          pageIdx,
          itemKey,
          screenWidth,
          estimatedHeight,
          _handleImageResolved,
          _handleImageFailed,
        ),
      );
    }

    return ViewerImageTile(
      key: ValueKey('page_$pageIdx'),
      itemKey: itemKey,
      index: pageIdx,
      imageLoader: widget.imageLoader!,
      screenWidth: screenWidth,
      estimatedHeight: estimatedHeight,
      onImageResolved: _handleImageResolved,
      onImageFailed: _handleImageFailed,
    );
  }
}

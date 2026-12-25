import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:mekuru/core/widgets/comic_card.dart';
import 'package:mekuru/core/widgets/comic_grid/comic_grid_footer.dart';
import 'package:mekuru/core/widgets/comic_grid/comic_grid_layout_spec.dart';
import 'package:mekuru/features/comic/domain/models/comic_card_data.dart';
import 'package:mekuru/features/explore/domain/services/prefetch_policy.dart';

/// 專業響應式漫畫格線視口。
///
/// 特色：
/// 1. 透過 [ComicGridLayoutSpec] 自動適配手機/平板/寬螢幕欄數，並以確定性公式計算純資料內容高度。
/// 2. 資料 `SliverGrid` 與狀態 [ComicGridFooter] 嚴格拆分為獨立 Sliver，完全消除假 loading block
///    撐高 `maxScrollExtent` 導致的延遲觸發瑕疵。
/// 3. 內建事件驅動之可視範圍預載機制（`ScrollUpdateNotification` + `ScrollMetricsNotification` +
///    `didUpdateWidget` 同幀合併排程），同時覆蓋滑動提前預載與視窗未填滿自動補頁（Underflow）。
/// 4. 動態配置 `cacheExtent` 並傳遞 `targetDecodeWidth` 給每張 [ComicCard]，平滑封面載入與解碼。
class ResponsiveComicGrid extends StatefulWidget {
  final List<ComicCardData> comics;
  final void Function(ComicCardData comic) onTap;
  final void Function(ComicCardData comic)? onLongPress;
  final ScrollController? controller;
  final Key? scrollKey;
  final ScrollPhysics? physics;
  final GridFooterState footerState;
  final bool canAutoPrefetch;
  final Object? prefetchToken;
  final VoidCallback? onPrefetchRequested;
  final PrefetchPolicy prefetchPolicy;
  final int? overrideCrossAxisCount;
  final Widget? emptyState;

  const ResponsiveComicGrid({
    super.key,
    required this.comics,
    required this.onTap,
    this.onLongPress,
    this.controller,
    this.scrollKey,
    this.physics,
    this.footerState = const GridFooterState.none(),
    this.canAutoPrefetch = false,
    this.prefetchToken,
    this.onPrefetchRequested,
    this.prefetchPolicy = const PrefetchPolicy(),
    this.overrideCrossAxisCount,
    this.emptyState,
  });

  @override
  State<ResponsiveComicGrid> createState() => _ResponsiveComicGridState();
}

class _ResponsiveComicGridState extends State<ResponsiveComicGrid> {
  ScrollController? _internalController;
  ComicGridLayoutSpec? _latestSpec;
  double _latestViewportHeight = 0.0;
  double _latestScrollOffset = 0.0;
  bool _prefetchCheckScheduled = false;

  ScrollController get _effectiveController =>
      widget.controller ?? (_internalController ??= ScrollController());

  @override
  void initState() {
    super.initState();
    if (widget.canAutoPrefetch) {
      _schedulePrefetchEvaluation();
    }
  }

  @override
  void didUpdateWidget(covariant ResponsiveComicGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == null && widget.controller != null) {
      _internalController?.dispose();
      _internalController = null;
    }

    final shouldReevaluate = widget.canAutoPrefetch &&
        (!oldWidget.canAutoPrefetch ||
            oldWidget.prefetchToken != widget.prefetchToken ||
            oldWidget.comics.length != widget.comics.length ||
            oldWidget.prefetchPolicy != widget.prefetchPolicy ||
            oldWidget.overrideCrossAxisCount != widget.overrideCrossAxisCount);

    if (shouldReevaluate) {
      _schedulePrefetchEvaluation();
    }
  }

  @override
  void dispose() {
    _internalController?.dispose();
    _internalController = null;
    super.dispose();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;

    if (notification is ScrollUpdateNotification ||
        notification is ScrollMetricsNotification) {
      _latestViewportHeight = notification.metrics.viewportDimension;
      _latestScrollOffset = notification.metrics.pixels;
      if (widget.canAutoPrefetch) {
        _schedulePrefetchEvaluation();
      }
    }
    return false;
  }

  void _schedulePrefetchEvaluation() {
    if (_prefetchCheckScheduled || !mounted) return;
    _prefetchCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _evaluatePrefetch();
    });
  }

  void _evaluatePrefetch() {
    _prefetchCheckScheduled = false;
    if (!mounted) return;
    if (!widget.canAutoPrefetch || widget.onPrefetchRequested == null) return;

    final spec = _latestSpec;
    if (spec == null) return;

    double viewportHeight = _latestViewportHeight;
    double scrollOffset = _latestScrollOffset;

    if (_effectiveController.hasClients) {
      final position = _effectiveController.position;
      if (position.hasViewportDimension) {
        viewportHeight = position.viewportDimension;
      }
      if (position.hasPixels) {
        scrollOffset = position.pixels;
      }
    }

    final metrics = ViewportPrefetchMetrics(
      viewportHeight: viewportHeight,
      scrollOffset: scrollOffset,
      contentExtent: spec.computeContentExtent(widget.comics.length),
      rowStride: spec.rowStride,
      itemCount: widget.comics.length,
    );

    final decision = widget.prefetchPolicy.evaluate(metrics);
    if (decision.shouldPrefetch) {
      widget.onPrefetchRequested!();
    }
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final mediaHeight = MediaQuery.sizeOf(context).height;

    return LayoutBuilder(
      builder: (context, constraints) {
        final spec = ComicGridLayoutSpec.resolve(
          availableWidth: constraints.maxWidth,
          devicePixelRatio: dpr,
          overrideCrossAxisCount: widget.overrideCrossAxisCount,
        );
        final viewportHeight =
            constraints.hasBoundedHeight && constraints.maxHeight > 0
                ? constraints.maxHeight
                : mediaHeight;

        final geometryChanged =
            _latestSpec != spec ||
            (_latestViewportHeight - viewportHeight).abs() > 0.5;
        _latestSpec = spec;
        if (viewportHeight > 0) {
          _latestViewportHeight = viewportHeight;
        }
        if (geometryChanged && widget.canAutoPrefetch) {
          _schedulePrefetchEvaluation();
        }

        final hasComics = widget.comics.isNotEmpty;

        return NotificationListener<ScrollNotification>(
          onNotification: _handleScrollNotification,
          child: CustomScrollView(
            key: widget.scrollKey,
            controller: _effectiveController,
            physics: widget.physics ?? const AlwaysScrollableScrollPhysics(),
            scrollCacheExtent:
                ScrollCacheExtent.pixels(spec.computeCacheExtent(viewportHeight)),
            slivers: [
              if (hasComics)
                SliverPadding(
                  padding: spec.padding,
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: spec.crossAxisCount,
                      childAspectRatio: spec.childAspectRatio,
                      crossAxisSpacing: spec.crossAxisSpacing,
                      mainAxisSpacing: spec.mainAxisSpacing,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final data = widget.comics[index];
                        return ComicCard(
                          key: ValueKey('${data.providerId}_${data.comicId}'),
                          data: data,
                          targetDecodeWidth: spec.targetDecodeWidth,
                          onTap: () => widget.onTap(data),
                          onLongPress: widget.onLongPress != null
                              ? () => widget.onLongPress!(data)
                              : null,
                        );
                      },
                      findChildIndexCallback: (Key itemKey) {
                        if (itemKey is ValueKey<String>) {
                          final keyVal = itemKey.value;
                          final foundIndex = widget.comics.indexWhere(
                            (c) => '${c.providerId}_${c.comicId}' == keyVal,
                          );
                          return foundIndex == -1 ? null : foundIndex;
                        }
                        return null;
                      },
                      childCount: widget.comics.length,
                    ),
                  ),
                )
              else if (widget.emptyState != null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: widget.emptyState!,
                ),
              if (hasComics)
                SliverToBoxAdapter(
                  child: ComicGridFooter(state: widget.footerState),
                ),
            ],
          ),
        );
      },
    );
  }
}

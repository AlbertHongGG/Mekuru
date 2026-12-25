import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// 響應式漫畫格線的確定性幾何規格。
///
/// 職責：
/// 1. 依可用寬度決定響應式欄數（手機 2 欄 / 平板 3 欄 / 寬螢幕 4 欄）。
/// 2. 精確計算單卡寬高、單列步距與純資料內容高度 `computeContentExtent(itemCount)`，
///    供視口預載策略直接運算，完全不依賴 `maxScrollExtent` 與 Footer 高度。
/// 3. 計算合適的 `cacheExtent` 與封面解碼寬度 `targetDecodeWidth`，減少滑動卡頓與記憶體浪費。
@immutable
class ComicGridLayoutSpec {
  static const double defaultChildAspectRatio = 0.75;
  static const double defaultCrossAxisSpacing = 8.0;
  static const double defaultMainAxisSpacing = 12.0;
  static const EdgeInsets defaultPadding = EdgeInsets.all(12.0);

  final double availableWidth;
  final int crossAxisCount;
  final double childAspectRatio;
  final double crossAxisSpacing;
  final double mainAxisSpacing;
  final EdgeInsets padding;
  final double cardWidth;
  final double cardHeight;
  final int targetDecodeWidth;

  const ComicGridLayoutSpec._({
    required this.availableWidth,
    required this.crossAxisCount,
    required this.childAspectRatio,
    required this.crossAxisSpacing,
    required this.mainAxisSpacing,
    required this.padding,
    required this.cardWidth,
    required this.cardHeight,
    required this.targetDecodeWidth,
  });

  /// 依可用寬度與裝置像素密度推導完整格線幾何規格。
  factory ComicGridLayoutSpec.resolve({
    required double availableWidth,
    required double devicePixelRatio,
    int? overrideCrossAxisCount,
    double childAspectRatio = defaultChildAspectRatio,
    double crossAxisSpacing = defaultCrossAxisSpacing,
    double mainAxisSpacing = defaultMainAxisSpacing,
    EdgeInsets padding = defaultPadding,
  }) {
    final safeWidth = availableWidth > 0 ? availableWidth : 360.0;
    final safeDpr = devicePixelRatio > 0 ? devicePixelRatio : 2.0;
    final columns =
        overrideCrossAxisCount ?? resolveCrossAxisCount(safeWidth);

    final totalHorizontalSpacing =
        padding.horizontal + crossAxisSpacing * (columns - 1);
    final rawCardWidth = (safeWidth - totalHorizontalSpacing) / columns;
    final cardWidth = rawCardWidth > 1.0 ? rawCardWidth : 1.0;
    final cardHeight = cardWidth / childAspectRatio;
    final targetDecodeWidth =
        (cardWidth * safeDpr).round().clamp(240, 720);

    return ComicGridLayoutSpec._(
      availableWidth: safeWidth,
      crossAxisCount: columns,
      childAspectRatio: childAspectRatio,
      crossAxisSpacing: crossAxisSpacing,
      mainAxisSpacing: mainAxisSpacing,
      padding: padding,
      cardWidth: cardWidth,
      cardHeight: cardHeight,
      targetDecodeWidth: targetDecodeWidth,
    );
  }

  /// 依螢幕寬度斷點計算欄數：`<600: 2`、`600~899: 3`、`>=900: 4`。
  static int resolveCrossAxisCount(double width) {
    if (width >= 900) return 4;
    if (width >= 600) return 3;
    return 2;
  }

  /// 單列垂直步距（卡片高度 + 列間距）。
  double get rowStride => cardHeight + mainAxisSpacing;

  /// 精確計算 [itemCount] 筆真實漫畫卡片佔用的垂直內容總高度（不含 Footer）。
  double computeContentExtent(int itemCount) {
    if (itemCount <= 0) return 0.0;
    final rowCount = (itemCount + crossAxisCount - 1) ~/ crossAxisCount;
    return padding.top +
        rowCount * cardHeight +
        (rowCount - 1) * mainAxisSpacing;
  }

  /// 計算建議的 `CustomScrollView.cacheExtent`，讓即將進入視窗的封面提前開始載入。
  double computeCacheExtent(double viewportHeight) {
    if (viewportHeight <= 0) return rowStride * 2;
    final byViewport = viewportHeight * 1.2;
    final byRows = rowStride * 2;
    return byViewport > byRows ? byViewport : byRows;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ComicGridLayoutSpec &&
        other.availableWidth == availableWidth &&
        other.crossAxisCount == crossAxisCount &&
        other.childAspectRatio == childAspectRatio &&
        other.crossAxisSpacing == crossAxisSpacing &&
        other.mainAxisSpacing == mainAxisSpacing &&
        other.padding == padding &&
        other.targetDecodeWidth == targetDecodeWidth;
  }

  @override
  int get hashCode => Object.hash(
        availableWidth,
        crossAxisCount,
        childAspectRatio,
        crossAxisSpacing,
        mainAxisSpacing,
        padding,
        targetDecodeWidth,
      );
}

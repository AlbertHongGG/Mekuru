import 'package:freezed_annotation/freezed_annotation.dart';

part 'reading_position.freezed.dart';
part 'reading_position.g.dart';

/// 閱讀定位的視窗基準邊緣
enum ReadingAnchorEdge {
  /// 頁面以「頂端對齊視窗頂端」為基準，配合 [pageOffsetRatio] 記錄頁內偏移
  top,

  /// 頁面以「底端貼齊視窗底端」為基準（用於章節捲動至最底部時）
  bottom,
}

/// 強型別閱讀位置值物件，取代原本的像素魔術數字打包。
@freezed
abstract class ReadingPosition with _$ReadingPosition {
  const ReadingPosition._();

  const factory ReadingPosition({
    required int pageIndex,
    @Default(0.0) double pageOffsetRatio,
    @Default(ReadingAnchorEdge.top) ReadingAnchorEdge anchorEdge,
  }) = _ReadingPosition;

  factory ReadingPosition.start() => const ReadingPosition(
        pageIndex: 0,
        pageOffsetRatio: 0.0,
        anchorEdge: ReadingAnchorEdge.top,
      );

  factory ReadingPosition.bottom(int lastPageIndex) => ReadingPosition(
        pageIndex: lastPageIndex < 0 ? 0 : lastPageIndex,
        pageOffsetRatio: 0.0,
        anchorEdge: ReadingAnchorEdge.bottom,
      );

  /// 確保頁碼與比例落在合法範圍內
  ReadingPosition clampedTo(int totalPages) {
    if (totalPages <= 0) return ReadingPosition.start();
    final clampedIndex = pageIndex.clamp(0, totalPages - 1);
    final clampedRatio = anchorEdge == ReadingAnchorEdge.bottom
        ? 0.0
        : pageOffsetRatio.clamp(0.0, 1.0);
    return ReadingPosition(
      pageIndex: clampedIndex,
      pageOffsetRatio: clampedRatio,
      anchorEdge: anchorEdge,
    );
  }

  factory ReadingPosition.fromJson(Map<String, dynamic> json) =>
      _$ReadingPositionFromJson(json);
}

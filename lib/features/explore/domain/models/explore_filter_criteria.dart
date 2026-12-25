import 'package:flutter/foundation.dart';
import 'package:mekuru/features/comic/domain/models/comic_card_data.dart';

/// 封裝探索頁標籤篩選條件的純領域值物件。
///
/// 支援包含模式（作品必須包含全部已選標籤）與排除模式（作品不得包含任一已選標籤），
/// 將篩選邏輯徹底自 UI `build()` 抽離至領域層。
@immutable
class ExploreFilterCriteria {
  final Set<String> activeTags;
  final bool isExcludeMode;

  const ExploreFilterCriteria({
    this.activeTags = const {},
    this.isExcludeMode = false,
  });

  bool get isActive => activeTags.isNotEmpty;

  /// 評估單一漫畫是否符合目前篩選條件。
  bool matches(ComicCardData comic) {
    if (activeTags.isEmpty) return true;
    if (isExcludeMode) {
      return !comic.tags.any(activeTags.contains);
    }
    return activeTags.every(comic.tags.contains);
  }

  /// 套用篩選條件並回傳不可變視圖友善的新清單。
  List<ComicCardData> apply(List<ComicCardData> source) {
    if (activeTags.isEmpty) {
      return List<ComicCardData>.unmodifiable(source);
    }
    return List<ComicCardData>.unmodifiable(source.where(matches));
  }

  ExploreFilterCriteria toggleTag(String tag) {
    final next = Set<String>.from(activeTags);
    if (!next.remove(tag)) {
      next.add(tag);
    }
    return ExploreFilterCriteria(
      activeTags: Set<String>.unmodifiable(next),
      isExcludeMode: isExcludeMode,
    );
  }

  ExploreFilterCriteria toggleExcludeMode() {
    return ExploreFilterCriteria(
      activeTags: activeTags,
      isExcludeMode: !isExcludeMode,
    );
  }

  ExploreFilterCriteria clearTags() {
    if (activeTags.isEmpty) return this;
    return ExploreFilterCriteria(
      activeTags: const {},
      isExcludeMode: isExcludeMode,
    );
  }

  ExploreFilterCriteria copyWith({
    Set<String>? activeTags,
    bool? isExcludeMode,
  }) {
    return ExploreFilterCriteria(
      activeTags: activeTags != null
          ? Set<String>.unmodifiable(activeTags)
          : this.activeTags,
      isExcludeMode: isExcludeMode ?? this.isExcludeMode,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ExploreFilterCriteria &&
        other.isExcludeMode == isExcludeMode &&
        setEquals(other.activeTags, activeTags);
  }

  @override
  int get hashCode =>
      Object.hash(isExcludeMode, Object.hashAllUnordered(activeTags));
}

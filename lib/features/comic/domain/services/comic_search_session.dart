import 'dart:math';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/core/search/search_query.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/paginated_result.dart';
import 'package:mekuru/features/comic/domain/repositories/i_comic_repository.dart';

/// 單頁多變體搜尋結果，同時攜帶合併後的分頁資料與可選之部分變體失敗資訊。
@immutable
class SearchPageOutcome {
  final PaginatedResult<ComicSearchResult> paginated;
  final List<Failure> partialFailures;

  const SearchPageOutcome({
    required this.paginated,
    this.partialFailures = const [],
  });

  bool get hasPartialFailures => partialFailures.isNotEmpty;
}

class _VariantCursor {
  final String keyword;
  bool hasNext = true;

  _VariantCursor(this.keyword);
}

/// 單次搜尋脈絡的有狀態多變體分頁協調器。
///
/// 核心能力：
/// 1. 為每個遠端查詢變體（例如繁體與簡體）維護獨立 `hasNext` 游標；
///    任一變體耗盡後，後續分頁絕不再對該變體發送無效請求。
/// 2. 依使用者輸入字體優先序進行交叉合併（Interleave），並依 `comicId` 去重。
/// 3. 全部活躍變體失敗或遭主動取消時保留游標並回傳 `Error`（可安全重試同一頁）；
///    部分變體失敗時保留成功資料並透過 `partialFailures` 透明回報。
class ComicSearchSession {
  final IComicRepository repository;
  final String providerId;
  final SearchQuery query;
  final List<_VariantCursor> _cursors;

  ComicSearchSession({
    required this.repository,
    required this.providerId,
    required this.query,
  }) : _cursors = [
          for (final variant in query.remoteVariants) _VariantCursor(variant),
        ];

  bool get hasNext => _cursors.any((cursor) => cursor.hasNext);

  Future<Result<SearchPageOutcome, Failure>> fetchPage(
    int page, {
    CancelToken? cancelToken,
  }) async {
    if (cancelToken?.isCancelled ?? false) {
      return const Error(CancelledFailure());
    }

    if (query.isEmpty) {
      return Success(SearchPageOutcome(
        paginated: PaginatedResult<ComicSearchResult>(
          items: const [],
          page: page,
          hasNext: false,
        ),
      ));
    }

    final activeCursors =
        _cursors.where((cursor) => cursor.hasNext).toList(growable: false);
    if (activeCursors.isEmpty) {
      return Success(SearchPageOutcome(
        paginated: PaginatedResult<ComicSearchResult>(
          items: const [],
          page: page,
          hasNext: false,
        ),
      ));
    }

    final results = await Future.wait(
      activeCursors.map(
        (cursor) => repository.searchComics(
          providerId,
          cursor.keyword,
          page,
          cancelToken: cancelToken,
        ),
      ),
    );

    // 若等待期間已遭主動取消，直接放棄更新游標並回傳 CancelledFailure
    if (cancelToken?.isCancelled ?? false) {
      return const Error(CancelledFailure());
    }

    final succeededLists = <List<ComicSearchResult>>[];
    final failures = <Failure>[];

    for (int i = 0; i < activeCursors.length; i++) {
      final cursor = activeCursors[i];
      final result = results[i];

      result.fold(
        (paginated) {
          cursor.hasNext = paginated.hasNext && paginated.items.isNotEmpty;
          succeededLists.add(paginated.items);
        },
        (failure) {
          failures.add(failure);
          if (failure is! CancelledFailure) {
            debugPrint(
              '[ComicSearchSession] Variant "${cursor.keyword}" page $page failed: ${failure.message}',
            );
          }
        },
      );
    }

    // 全部活躍變體皆失敗或取消：不更動游標狀態，讓使用者手動重試可再次嘗試本頁
    if (succeededLists.isEmpty) {
      return Error(failures.first);
    }

    final mergedItems = _interleaveAndDeduplicate(succeededLists);
    final overallHasNext = _cursors.any((cursor) => cursor.hasNext);

    return Success(SearchPageOutcome(
      paginated: PaginatedResult<ComicSearchResult>(
        items: mergedItems,
        page: page,
        hasNext: overallHasNext,
      ),
      partialFailures: List<Failure>.unmodifiable(failures),
    ));
  }

  List<ComicSearchResult> _interleaveAndDeduplicate(
    List<List<ComicSearchResult>> lists,
  ) {
    if (lists.length == 1) {
      final seen = <String>{};
      return lists.first
          .where((item) => seen.add(item.comicId))
          .toList(growable: false);
    }

    int maxLength = 0;
    for (final list in lists) {
      maxLength = max(maxLength, list.length);
    }

    final seenIds = <String>{};
    final merged = <ComicSearchResult>[];

    for (int i = 0; i < maxLength; i++) {
      for (final list in lists) {
        if (i < list.length) {
          final item = list[i];
          if (seenIds.add(item.comicId)) {
            merged.add(item);
          }
        }
      }
    }
    return merged;
  }
}

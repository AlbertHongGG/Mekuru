import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/core/search/search_query.dart';
import 'package:mekuru/features/comic/domain/models/comic_card_data.dart';
import 'package:mekuru/features/comic/domain/models/provider_descriptor.dart';
import 'package:mekuru/features/comic/domain/repositories/i_comic_repository.dart';
import 'package:mekuru/features/comic/domain/services/comic_search_session.dart';
import 'package:mekuru/features/search/domain/models/provider_slot_status.dart';
import 'package:mekuru/features/search/domain/services/global_search_ranker.dart';

/// 首頁波次載入或失敗重試時串流發射的增量更新快照。
@immutable
class GlobalSearchStreamUpdate {
  /// 目前 Page 1 已合併排序的完整清單（僅於首頁波次／首頁重試時有效）。
  final List<ComicCardData> page1Items;

  /// 若重試發生於已翻頁之後，回傳應附加於池子尾端的新項目。
  final List<ComicCardData> appendedItems;

  /// 各來源的最新狀態快照。
  final Map<String, ProviderSlotState> slots;

  /// 是否仍有任一來源可以載入下一頁。
  final bool hasNext;

  /// 本輪是否所有進行中來源皆已結束。
  final bool isBatchCompleted;

  const GlobalSearchStreamUpdate({
    required this.page1Items,
    this.appendedItems = const [],
    required this.slots,
    required this.hasNext,
    required this.isBatchCompleted,
  });
}

/// 翻頁（Page 2+）的回傳結果，僅包含應嚴格附加於清單尾端的新項目。
@immutable
class GlobalSearchAppendOutcome {
  final List<ComicCardData> appendedItems;
  final Map<String, ProviderSlotState> slots;
  final bool hasNext;
  final Failure? allFailedError;

  const GlobalSearchAppendOutcome({
    required this.appendedItems,
    required this.slots,
    required this.hasNext,
    this.allFailedError,
  });

  bool get isTotalFailure => allFailedError != null;
}

class _ProviderCursor {
  final ProviderDescriptor descriptor;
  final ComicSearchSession session;
  int nextPage = 1;
  ProviderSlotState slotState;
  List<ComicCardData> page1Items = const [];
  CancelToken? activeToken;

  _ProviderCursor({
    required this.descriptor,
    required this.session,
  }) : slotState = ProviderSlotState(
          providerId: descriptor.id,
          providerName: descriptor.name,
        );
}

/// 跨來源單一池子的多游標搜尋協調器。
///
/// 職責：
/// 1. 為每個參與全域搜尋的來源組合獨立 [ComicSearchSession]，復用繁簡展開與變體止損。
/// 2. 以受控並發池（預設同時最多 4 個來源）執行多來源搜尋，避免瞬間打爆網路。
/// 3. 首頁透過 Stream 逐來源即時回報並由 [GlobalSearchRanker] 排序；
///    第 2 頁起僅對尚有下一頁的活躍來源拉取，並嚴格附加於尾端確保畫面不跳動。
/// 4. 支援單源／全部失敗來源重試與 `cancelAll()` 即時中斷進行中請求。
class GlobalSearchSession {
  final IComicRepository repository;
  final SearchQuery query;
  final List<ProviderDescriptor> providers;
  final GlobalSearchRanker ranker;
  final int maxConcurrentProviders;

  late final List<_ProviderCursor> _cursors;
  late final Map<String, _ProviderCursor> _cursorById;
  late final List<String> _providerOrder;
  final Set<String> _emittedKeys = {};

  bool _isCancelled = false;
  bool _hasFetchedBeyondPage1 = false;

  GlobalSearchSession({
    required this.repository,
    required this.query,
    required this.providers,
    this.ranker = const GlobalSearchRanker(),
    this.maxConcurrentProviders = 4,
  }) {
    _cursors = providers
        .map(
          (descriptor) => _ProviderCursor(
            descriptor: descriptor,
            session: ComicSearchSession(
              repository: repository,
              providerId: descriptor.id,
              query: query,
            ),
          ),
        )
        .toList(growable: false);
    _cursorById = {
      for (final c in _cursors) c.descriptor.id: c,
    };
    _providerOrder =
        providers.map((d) => d.id).toList(growable: false);
  }

  bool get isCancelled => _isCancelled;

  bool get hasNext => _cursors.any((c) => c.slotState.hasNext);

  bool get hasFailedProviders => _cursors.any((c) => c.slotState.isFailed);

  Map<String, ProviderSlotState> get slotsSnapshot =>
      Map<String, ProviderSlotState>.unmodifiable({
        for (final c in _cursors) c.descriptor.id: c.slotState,
      });

  /// 執行所有目標來源的第 1 頁併發搜尋，並隨各來源完成即時串流回報。
  Stream<GlobalSearchStreamUpdate> fetchInitialPage() {
    final controller = StreamController<GlobalSearchStreamUpdate>();

    Future<void> run() async {
      if (_isCancelled || query.isEmpty || _cursors.isEmpty) {
        if (!controller.isClosed) {
          controller.add(GlobalSearchStreamUpdate(
            page1Items: const [],
            slots: slotsSnapshot,
            hasNext: false,
            isBatchCompleted: true,
          ));
          await controller.close();
        }
        return;
      }

      for (final cursor in _cursors) {
        cursor.slotState = cursor.slotState.copyWith(
          phase: ProviderSlotPhase.loading,
          clearError: true,
        );
      }
      if (!controller.isClosed) {
        controller.add(GlobalSearchStreamUpdate(
          page1Items: const [],
          slots: slotsSnapshot,
          hasNext: false,
          isBatchCompleted: false,
        ));
      }

      await _runPool(
        _cursors,
        (cursor) async {
          await _fetchCursorPage1(cursor);
          if (_isCancelled || controller.isClosed) return;

          final rankedPage1 = _buildRankedPage1();
          final allDone = _cursors.every((c) => c.slotState.isFinished);
          controller.add(GlobalSearchStreamUpdate(
            page1Items: rankedPage1,
            slots: slotsSnapshot,
            hasNext: hasNext,
            isBatchCompleted: allDone,
          ));
        },
      );

      if (!_isCancelled && !controller.isClosed) {
        final rankedPage1 = _buildRankedPage1();
        _emittedKeys
          ..clear()
          ..addAll(rankedPage1.map(GlobalSearchRanker.itemKey));
        controller.add(GlobalSearchStreamUpdate(
          page1Items: rankedPage1,
          slots: slotsSnapshot,
          hasNext: hasNext,
          isBatchCompleted: true,
        ));
      }
      if (!controller.isClosed) {
        await controller.close();
      }
    }

    unawaited(run());
    return controller.stream;
  }

  /// 僅對尚有下一頁且未失敗的活躍來源拉取下一頁，排序去重後回傳應附加於尾端的新項目。
  Future<GlobalSearchAppendOutcome> fetchNextPage() async {
    if (_isCancelled) {
      return GlobalSearchAppendOutcome(
        appendedItems: const [],
        slots: slotsSnapshot,
        hasNext: hasNext,
        allFailedError: const CancelledFailure(),
      );
    }

    final activeCursors = _cursors
        .where((c) => c.slotState.hasNext && !c.slotState.isFailed)
        .toList(growable: false);

    if (activeCursors.isEmpty) {
      return GlobalSearchAppendOutcome(
        appendedItems: const [],
        slots: slotsSnapshot,
        hasNext: false,
      );
    }

    _hasFetchedBeyondPage1 = true;

    for (final cursor in activeCursors) {
      cursor.slotState = cursor.slotState.copyWith(
        phase: ProviderSlotPhase.loading,
        clearError: true,
      );
    }

    final batchBuckets = <String, List<ComicCardData>>{};
    final failures = <Failure>[];
    int succeededCount = 0;

    await _runPool(
      activeCursors,
      (cursor) async {
        final token = CancelToken();
        cursor.activeToken = token;
        final targetPage = cursor.nextPage;

        final result =
            await cursor.session.fetchPage(targetPage, cancelToken: token);
        cursor.activeToken = null;
        if (_isCancelled) return;

        result.fold(
          (outcome) {
            succeededCount++;
            final incoming = outcome.paginated.items
                .map(
                  (comic) => ComicCardData.fromComic(
                    comic,
                    sourceLabel: cursor.descriptor.name,
                  ),
                )
                .toList(growable: false);

            batchBuckets[cursor.descriptor.id] = incoming;
            cursor.nextPage = targetPage + 1;

            final effectiveHasNext =
                outcome.paginated.hasNext && incoming.isNotEmpty;
            final totalLoaded = cursor.slotState.loadedCount + incoming.length;

            cursor.slotState = cursor.slotState.copyWith(
              phase: effectiveHasNext
                  ? ProviderSlotPhase.succeeded
                  : (totalLoaded > 0
                      ? ProviderSlotPhase.exhausted
                      : ProviderSlotPhase.empty),
              loadedCount: totalLoaded,
              hasNext: effectiveHasNext,
              clearError: true,
            );
          },
          (failure) {
            if (failure is CancelledFailure) return;
            failures.add(failure);
            // 保留 nextPage 與 hasNext=true，讓使用者手動重試時能續載同一頁
            cursor.slotState = cursor.slotState.copyWith(
              phase: ProviderSlotPhase.failed,
              hasNext: true,
              errorMessage: failure.message,
            );
          },
        );
      },
    );

    if (_isCancelled) {
      return GlobalSearchAppendOutcome(
        appendedItems: const [],
        slots: slotsSnapshot,
        hasNext: hasNext,
        allFailedError: const CancelledFailure(),
      );
    }

    if (succeededCount == 0 && failures.isNotEmpty) {
      return GlobalSearchAppendOutcome(
        appendedItems: const [],
        slots: slotsSnapshot,
        hasNext: hasNext,
        allFailedError: failures.first,
      );
    }

    final appended = ranker.rank(
      query: query,
      providerBuckets: batchBuckets,
      providerOrder: _providerOrder,
      excludeKeys: _emittedKeys,
    );
    _emittedKeys.addAll(appended.map(GlobalSearchRanker.itemKey));

    return GlobalSearchAppendOutcome(
      appendedItems: appended,
      slots: slotsSnapshot,
      hasNext: hasNext,
    );
  }

  /// 重試所有失敗的來源（或指定 [singleProviderId]）。
  Stream<GlobalSearchStreamUpdate> retryFailedProviders({
    String? singleProviderId,
  }) {
    final controller = StreamController<GlobalSearchStreamUpdate>();

    Future<void> run() async {
      final targets = singleProviderId != null
          ? [
              if (_cursorById[singleProviderId] != null &&
                  _cursorById[singleProviderId]!.slotState.isFailed)
                _cursorById[singleProviderId]!,
            ]
          : _cursors.where((c) => c.slotState.isFailed).toList(growable: false);

      if (_isCancelled || targets.isEmpty) {
        if (!controller.isClosed) {
          controller.add(GlobalSearchStreamUpdate(
            page1Items: _buildRankedPage1(),
            slots: slotsSnapshot,
            hasNext: hasNext,
            isBatchCompleted: true,
          ));
          await controller.close();
        }
        return;
      }

      for (final cursor in targets) {
        cursor.slotState = cursor.slotState.copyWith(
          phase: ProviderSlotPhase.loading,
          clearError: true,
        );
      }
      if (!controller.isClosed) {
        controller.add(GlobalSearchStreamUpdate(
          page1Items: _buildRankedPage1(),
          slots: slotsSnapshot,
          hasNext: hasNext,
          isBatchCompleted: false,
        ));
      }

      await _runPool(
        targets,
        (cursor) async {
          if (cursor.nextPage == 1) {
            await _fetchCursorPage1(cursor);
            if (_isCancelled || controller.isClosed) return;

            if (!_hasFetchedBeyondPage1) {
              final rankedPage1 = _buildRankedPage1();
              _emittedKeys
                ..clear()
                ..addAll(rankedPage1.map(GlobalSearchRanker.itemKey));
              controller.add(GlobalSearchStreamUpdate(
                page1Items: rankedPage1,
                slots: slotsSnapshot,
                hasNext: hasNext,
                isBatchCompleted:
                    targets.every((c) => c.slotState.isFinished),
              ));
            } else {
              // 使用者已經往下翻頁：將重試救回的結果附加於尾端避免上方跳動
              final appended = ranker.rank(
                query: query,
                providerBuckets: {cursor.descriptor.id: cursor.page1Items},
                providerOrder: [cursor.descriptor.id],
                excludeKeys: _emittedKeys,
              );
              _emittedKeys.addAll(appended.map(GlobalSearchRanker.itemKey));
              controller.add(GlobalSearchStreamUpdate(
                page1Items: const [],
                appendedItems: appended,
                slots: slotsSnapshot,
                hasNext: hasNext,
                isBatchCompleted:
                    targets.every((c) => c.slotState.isFinished),
              ));
            }
          } else {
            final token = CancelToken();
            cursor.activeToken = token;
            final targetPage = cursor.nextPage;
            final result =
                await cursor.session.fetchPage(targetPage, cancelToken: token);
            cursor.activeToken = null;
            if (_isCancelled || controller.isClosed) return;

            List<ComicCardData> appended = const [];
            result.fold(
              (outcome) {
                final incoming = outcome.paginated.items
                    .map(
                      (comic) => ComicCardData.fromComic(
                        comic,
                        sourceLabel: cursor.descriptor.name,
                      ),
                    )
                    .toList(growable: false);
                cursor.nextPage = targetPage + 1;
                final effectiveHasNext =
                    outcome.paginated.hasNext && incoming.isNotEmpty;
                final totalLoaded =
                    cursor.slotState.loadedCount + incoming.length;
                cursor.slotState = cursor.slotState.copyWith(
                  phase: effectiveHasNext
                      ? ProviderSlotPhase.succeeded
                      : (totalLoaded > 0
                          ? ProviderSlotPhase.exhausted
                          : ProviderSlotPhase.empty),
                  loadedCount: totalLoaded,
                  hasNext: effectiveHasNext,
                  clearError: true,
                );
                appended = ranker.rank(
                  query: query,
                  providerBuckets: {cursor.descriptor.id: incoming},
                  providerOrder: [cursor.descriptor.id],
                  excludeKeys: _emittedKeys,
                );
                _emittedKeys.addAll(appended.map(GlobalSearchRanker.itemKey));
              },
              (failure) {
                if (failure is CancelledFailure) return;
                cursor.slotState = cursor.slotState.copyWith(
                  phase: ProviderSlotPhase.failed,
                  hasNext: true,
                  errorMessage: failure.message,
                );
              },
            );

            controller.add(GlobalSearchStreamUpdate(
              page1Items: const [],
              appendedItems: appended,
              slots: slotsSnapshot,
              hasNext: hasNext,
              isBatchCompleted: targets.every((c) => c.slotState.isFinished),
            ));
          }
        },
      );

      if (!controller.isClosed) {
        await controller.close();
      }
    }

    unawaited(run());
    return controller.stream;
  }

  /// 立即取消所有進行中的來源請求。
  void cancelAll() {
    _isCancelled = true;
    for (final cursor in _cursors) {
      final token = cursor.activeToken;
      if (token != null && !token.isCancelled) {
        token.cancel('GlobalSearchSession cancelled');
      }
      cursor.activeToken = null;
    }
  }

  Future<void> _fetchCursorPage1(_ProviderCursor cursor) async {
    final token = CancelToken();
    cursor.activeToken = token;

    final result = await cursor.session.fetchPage(1, cancelToken: token);
    cursor.activeToken = null;
    if (_isCancelled) return;

    result.fold(
      (outcome) {
        final items = outcome.paginated.items
            .map(
              (comic) => ComicCardData.fromComic(
                comic,
                sourceLabel: cursor.descriptor.name,
              ),
            )
            .toList(growable: false);

        cursor.page1Items = items;
        cursor.nextPage = 2;

        final effectiveHasNext = outcome.paginated.hasNext && items.isNotEmpty;
        final phase = items.isEmpty
            ? ProviderSlotPhase.empty
            : (effectiveHasNext
                ? ProviderSlotPhase.succeeded
                : ProviderSlotPhase.exhausted);

        cursor.slotState = cursor.slotState.copyWith(
          phase: phase,
          loadedCount: items.length,
          hasNext: effectiveHasNext,
          clearError: true,
        );
      },
      (failure) {
        if (failure is CancelledFailure) return;
        cursor.slotState = cursor.slotState.copyWith(
          phase: ProviderSlotPhase.failed,
          hasNext: false,
          errorMessage: failure.message,
        );
      },
    );
  }

  List<ComicCardData> _buildRankedPage1() {
    final buckets = <String, List<ComicCardData>>{
      for (final c in _cursors)
        if (c.page1Items.isNotEmpty) c.descriptor.id: c.page1Items,
    };
    return ranker.rank(
      query: query,
      providerBuckets: buckets,
      providerOrder: _providerOrder,
    );
  }

  Future<void> _runPool(
    List<_ProviderCursor> items,
    Future<void> Function(_ProviderCursor cursor) worker,
  ) async {
    if (items.isEmpty) return;
    int nextIndex = 0;
    final concurrency = maxConcurrentProviders.clamp(1, items.length);

    Future<void> loop() async {
      while (!_isCancelled && nextIndex < items.length) {
        final idx = nextIndex++;
        await worker(items[idx]);
      }
    }

    await Future.wait(List.generate(concurrency, (_) => loop()));
  }
}

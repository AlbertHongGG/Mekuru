import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/data/providers/repository_providers.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/notifications/presentation/controllers/notification_controller.dart';
import 'package:mekuru/core/search/search_query.dart';
import 'package:mekuru/core/search/search_query_resolver.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/comic/domain/models/comic_card_data.dart';
import 'package:mekuru/features/comic/domain/models/feed_status.dart';
import 'package:mekuru/features/search/domain/models/provider_slot_status.dart';
import 'package:mekuru/features/search/domain/services/global_search_session.dart';
import 'package:mekuru/features/search/presentation/providers/search_history_provider.dart';
import 'package:mekuru/features/settings/presentation/providers/settings_provider.dart';

/// 全域單一池子搜尋狀態的單一真相來源（SSOT）。
@immutable
class GlobalSearchState {
  final FeedStatus status;
  final SearchQuery query;
  final List<ComicCardData> items;
  final Map<String, ProviderSlotState> providerSlots;
  final int pageBatchCount;
  final bool hasNext;
  final String? errorMessage;

  const GlobalSearchState({
    this.status = FeedStatus.initial,
    this.query = const SearchQuery.empty(),
    this.items = const [],
    this.providerSlots = const {},
    this.pageBatchCount = 0,
    this.hasNext = false,
    this.errorMessage,
  });

  int get totalProviderCount => providerSlots.length;

  int get finishedProviderCount =>
      providerSlots.values.where((s) => s.isFinished).length;

  int get loadingProviderCount =>
      providerSlots.values.where((s) => s.isLoading).length;

  int get failedProviderCount =>
      providerSlots.values.where((s) => s.isFailed).length;

  bool get hasLoadingProviders => loadingProviderCount > 0;
  bool get hasFailedProviders => failedProviderCount > 0;

  bool get isIdle => status == FeedStatus.initial && query.isEmpty;
  bool get isInitialLoading => status == FeedStatus.initialLoading;
  bool get isRefreshing => status == FeedStatus.refreshing;
  bool get isLoadingMore => status == FeedStatus.loadingMore;
  bool get hasInitialFailure => status == FeedStatus.initialFailure;
  bool get hasAppendFailure => status == FeedStatus.appendFailure;
  bool get isExhausted => status == FeedStatus.exhausted;

  /// 只有在首頁波次全部來源皆完成後才開放自動預載第 2 頁，避免首頁未齊就提前翻頁。
  bool get canAutoPrefetch =>
      status == FeedStatus.ready && hasNext && !hasLoadingProviders;

  bool get canManualLoadMore =>
      hasNext &&
      !hasLoadingProviders &&
      (status == FeedStatus.ready || status == FeedStatus.appendFailure);

  GlobalSearchState copyWith({
    FeedStatus? status,
    SearchQuery? query,
    List<ComicCardData>? items,
    Map<String, ProviderSlotState>? providerSlots,
    int? pageBatchCount,
    bool? hasNext,
    String? errorMessage,
    bool clearError = false,
  }) {
    return GlobalSearchState(
      status: status ?? this.status,
      query: query ?? this.query,
      items: items != null ? List<ComicCardData>.unmodifiable(items) : this.items,
      providerSlots: providerSlots != null
          ? Map<String, ProviderSlotState>.unmodifiable(providerSlots)
          : this.providerSlots,
      pageBatchCount: pageBatchCount ?? this.pageBatchCount,
      hasNext: hasNext ?? this.hasNext,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// 全域搜尋分頁狀態控制器。
///
/// 核心保證：
/// 1. 使用 `_requestGeneration` 與 `GlobalSearchSession.cancelAll()` 防止連搜競態與無效流量。
/// 2. Page 1 透過串流逐來源即時併入池子並依相關度交錯排序；Page 2 起嚴格尾端附加確保不跳動。
/// 3. 支援失敗來源獨立重試，以及於來源抽屜停用來源時零請求即時過濾池子。
class GlobalSearchNotifier extends Notifier<GlobalSearchState> {
  GlobalSearchSession? _activeSession;
  int _requestGeneration = 0;

  @override
  GlobalSearchState build() {
    ref.onDispose(() {
      _requestGeneration++;
      _activeSession?.cancelAll();
      _activeSession = null;
    });

    ref.listen<Set<String>>(
      settingsProvider.select((s) => s.disabledGlobalSearchProviderIds),
      (previous, next) {
        if (previous == null || setEquals(previous, next)) return;
        _handleDisabledProvidersChanged(previous, next);
      },
    );

    return const GlobalSearchState();
  }

  /// 發起全新全域搜尋（自動展開繁簡變體並寫入搜尋歷史）。
  Future<void> search(String rawQuery) async {
    final normalized = SearchQuery.normalize(rawQuery);
    if (normalized.isEmpty) {
      clear();
      return;
    }

    final generation = ++_requestGeneration;
    _activeSession?.cancelAll();
    _activeSession = null;

    final previewQuery = SearchQuery.literal(normalized);
    state = GlobalSearchState(
      status: FeedStatus.initialLoading,
      query: previewQuery,
    );

    unawaited(ref.read(searchHistoryProvider.notifier).record(normalized));

    final resolvedQuery =
        await ref.read(searchQueryResolverProvider).resolve(normalized);
    if (generation != _requestGeneration) return;

    await _startSessionForQuery(
      resolvedQuery,
      generation: generation,
      isRefresh: false,
    );
  }

  /// 下拉重新整理：保留既有池子畫面直到新第 1 頁結果回傳。
  Future<void> refresh() async {
    final currentQuery = state.query;
    if (currentQuery.isEmpty) return;

    final generation = ++_requestGeneration;
    _activeSession?.cancelAll();
    _activeSession = null;

    state = state.copyWith(
      status: state.items.isEmpty
          ? FeedStatus.initialLoading
          : FeedStatus.refreshing,
      clearError: true,
    );

    await _startSessionForQuery(
      currentQuery,
      generation: generation,
      isRefresh: true,
    );
  }

  /// 向下捲動載入下一頁（僅對未耗盡活躍來源拉取，嚴格附加於池子尾端）。
  Future<void> loadNextPage({bool isManual = false}) async {
    final session = _activeSession;
    if (session == null) return;
    if (isManual) {
      if (!state.canManualLoadMore) return;
    } else {
      if (!state.canAutoPrefetch) return;
    }

    final generation = _requestGeneration;
    state = state.copyWith(
      status: FeedStatus.loadingMore,
      clearError: true,
    );

    final outcome = await session.fetchNextPage();
    if (generation != _requestGeneration) return;

    if (outcome.allFailedError is CancelledFailure) return;

    if (outcome.isTotalFailure) {
      final errMsg = outcome.allFailedError!.message;
      ref.read(notificationProvider.notifier).showError('載入更多失敗: $errMsg');
      state = state.copyWith(
        status: FeedStatus.appendFailure,
        providerSlots: outcome.slots,
        hasNext: outcome.hasNext,
        errorMessage: errMsg,
      );
      return;
    }

    final mergedItems = [...state.items, ...outcome.appendedItems];
    state = state.copyWith(
      status: outcome.hasNext ? FeedStatus.ready : FeedStatus.exhausted,
      items: mergedItems,
      providerSlots: outcome.slots,
      pageBatchCount: state.pageBatchCount + 1,
      hasNext: outcome.hasNext,
      clearError: true,
    );
  }

  /// 重試失敗來源（不傳 [providerId] 則重試全部失敗來源）。
  Future<void> retryFailedProviders({String? providerId}) async {
    final session = _activeSession;
    if (session == null || !session.hasFailedProviders) return;

    final generation = _requestGeneration;
    final wasInitialFailure = state.hasInitialFailure;

    if (wasInitialFailure) {
      state = state.copyWith(
        status: FeedStatus.initialLoading,
        clearError: true,
      );
    }

    await for (final update
        in session.retryFailedProviders(singleProviderId: providerId)) {
      if (generation != _requestGeneration) return;

      final nextItems = update.appendedItems.isNotEmpty
          ? [...state.items, ...update.appendedItems]
          : (state.pageBatchCount <= 1 && update.page1Items.isNotEmpty
              ? update.page1Items
              : state.items);

      if (!update.isBatchCompleted) {
        state = state.copyWith(
          status: nextItems.isNotEmpty
              ? FeedStatus.ready
              : FeedStatus.initialLoading,
          items: nextItems,
          providerSlots: update.slots,
          hasNext: update.hasNext,
          clearError: true,
        );
        continue;
      }

      final allFailed = update.slots.isNotEmpty &&
          update.slots.values.every((s) => s.isFailed);

      if (nextItems.isEmpty && allFailed) {
        final firstErr = update.slots.values
            .map((s) => s.errorMessage)
            .whereType<String>()
            .firstOrNull;
        state = state.copyWith(
          status: FeedStatus.initialFailure,
          items: const [],
          providerSlots: update.slots,
          hasNext: false,
          errorMessage: firstErr ?? '所有來源皆載入失敗',
        );
      } else {
        state = state.copyWith(
          status: update.hasNext ? FeedStatus.ready : FeedStatus.exhausted,
          items: nextItems,
          providerSlots: update.slots,
          hasNext: update.hasNext,
          clearError: true,
        );
      }
    }
  }

  /// 清空搜尋並回到初始歷史紀錄畫面。
  void clear() {
    _requestGeneration++;
    _activeSession?.cancelAll();
    _activeSession = null;
    state = const GlobalSearchState();
  }

  Future<void> _startSessionForQuery(
    SearchQuery resolvedQuery, {
    required int generation,
    required bool isRefresh,
  }) async {
    final disabledIds =
        ref.read(settingsProvider).disabledGlobalSearchProviderIds;
    final registry = ref.read(providerRegistryProvider);
    final providers = registry
        .getSearchableProviders(disabledIds: disabledIds)
        .map((p) => p.descriptor)
        .toList(growable: false);

    if (providers.isEmpty) {
      state = GlobalSearchState(
        status: FeedStatus.exhausted,
        query: resolvedQuery,
        items: const [],
        providerSlots: const {},
        pageBatchCount: 0,
        hasNext: false,
      );
      return;
    }

    final session = GlobalSearchSession(
      repository: ref.read(comicRepositoryProvider),
      query: resolvedQuery,
      providers: providers,
    );
    _activeSession = session;

    await for (final update in session.fetchInitialPage()) {
      if (generation != _requestGeneration) return;

      if (!update.isBatchCompleted) {
        // 下拉重新整理期間若尚無新結果，先保留既有列表避免畫面閃爍
        final shouldPreserveOld = isRefresh && update.page1Items.isEmpty;
        final visibleItems =
            shouldPreserveOld ? state.items : update.page1Items;
        final nextStatus = shouldPreserveOld
            ? FeedStatus.refreshing
            : (update.page1Items.isNotEmpty
                ? FeedStatus.ready
                : FeedStatus.initialLoading);

        state = state.copyWith(
          status: nextStatus,
          query: resolvedQuery,
          items: visibleItems,
          providerSlots: update.slots,
          pageBatchCount: update.page1Items.isNotEmpty ? 1 : state.pageBatchCount,
          hasNext: update.hasNext,
          clearError: true,
        );
        continue;
      }

      final allFailed = update.slots.isNotEmpty &&
          update.slots.values.every((s) => s.isFailed);

      if (update.page1Items.isEmpty && allFailed) {
        final firstErr = update.slots.values
            .map((s) => s.errorMessage)
            .whereType<String>()
            .firstOrNull;
        if (isRefresh && state.items.isNotEmpty) {
          ref
              .read(notificationProvider.notifier)
              .showError('重新整理失敗: ${firstErr ?? '所有來源皆載入失敗'}');
          state = state.copyWith(
            status: state.hasNext ? FeedStatus.ready : FeedStatus.exhausted,
            clearError: true,
          );
        } else {
          state = state.copyWith(
            status: FeedStatus.initialFailure,
            query: resolvedQuery,
            items: const [],
            providerSlots: update.slots,
            pageBatchCount: 0,
            hasNext: false,
            errorMessage: firstErr ?? '所有來源皆載入失敗',
          );
        }
        return;
      }

      state = state.copyWith(
        status: update.hasNext ? FeedStatus.ready : FeedStatus.exhausted,
        query: resolvedQuery,
        items: update.page1Items,
        providerSlots: update.slots,
        pageBatchCount: 1,
        hasNext: update.hasNext,
        clearError: true,
      );
    }
  }

  void _handleDisabledProvidersChanged(
    Set<String> previousDisabled,
    Set<String> nextDisabled,
  ) {
    if (state.query.isEmpty) return;

    final reEnabledAny = previousDisabled.any((id) => !nextDisabled.contains(id));
    if (reEnabledAny) {
      // 有來源被重新啟用：直接以最新來源清單重跑本次查詢
      final generation = ++_requestGeneration;
      _activeSession?.cancelAll();
      _activeSession = null;
      state = state.copyWith(
        status: FeedStatus.initialLoading,
        items: const [],
        providerSlots: const {},
        pageBatchCount: 0,
        hasNext: false,
        clearError: true,
      );
      unawaited(
        _startSessionForQuery(
          state.query,
          generation: generation,
          isRefresh: false,
        ),
      );
      return;
    }

    // 僅停用部分來源：零網路請求即時自池子移除該來源項目
    final filteredItems = state.items
        .where((item) => !nextDisabled.contains(item.providerId))
        .toList(growable: false);
    final filteredSlots = Map<String, ProviderSlotState>.fromEntries(
      state.providerSlots.entries
          .where((e) => !nextDisabled.contains(e.key)),
    );
    final nextHasNext = filteredSlots.values.any((s) => s.hasNext);

    state = state.copyWith(
      status: nextHasNext ? FeedStatus.ready : FeedStatus.exhausted,
      items: filteredItems,
      providerSlots: filteredSlots,
      hasNext: nextHasNext,
      clearError: true,
    );
  }
}

final globalSearchProvider =
    NotifierProvider<GlobalSearchNotifier, GlobalSearchState>(
  GlobalSearchNotifier.new,
);

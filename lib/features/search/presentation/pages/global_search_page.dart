import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mekuru/core/routes/app_routes.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/comic_grid/comic_grid_footer.dart';
import 'package:mekuru/core/widgets/comic_grid/responsive_comic_grid.dart';
import 'package:mekuru/features/search/presentation/providers/global_search_provider.dart';
import 'package:mekuru/features/search/presentation/providers/search_history_provider.dart';
import 'package:mekuru/features/search/presentation/widgets/search_source_sheet.dart';
import 'package:mekuru/features/settings/presentation/providers/settings_provider.dart';

/// 獨立全域搜尋分頁（單一聚合池子，直接呈現所有啟用來源的搜尋結果）。
class GlobalSearchPage extends ConsumerStatefulWidget {
  const GlobalSearchPage({super.key});

  @override
  ConsumerState<GlobalSearchPage> createState() => _GlobalSearchPageState();
}

class _GlobalSearchPageState extends ConsumerState<GlobalSearchPage> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    final initialQuery = ref.read(globalSearchProvider).query.raw;
    _controller = TextEditingController(text: initialQuery);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submitSearch(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      _clearSearch();
      return;
    }
    HapticFeedback.lightImpact();
    _focusNode.unfocus();
    if (_controller.text != trimmed) {
      _controller.text = trimmed;
      _controller.selection = TextSelection.collapsed(offset: trimmed.length);
    }
    ref.read(globalSearchProvider.notifier).search(trimmed);
  }

  void _clearSearch() {
    _controller.clear();
    ref.read(globalSearchProvider.notifier).clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(globalSearchProvider);
    final notifier = ref.read(globalSearchProvider.notifier);
    final disabledIds = ref.watch(
      settingsProvider.select((s) => s.disabledGlobalSearchProviderIds),
    );

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: _buildSearchField(context),
        actions: [
          _buildSourceFilterAction(context, state, notifier, disabledIds),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          _buildStatusBanner(context, state, notifier),
          Expanded(child: _buildBody(context, state, notifier)),
        ],
      ),
    );
  }

  Widget _buildSearchField(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final fillColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);
    final hintColor = isDark ? Colors.white38 : Colors.black38;
    final iconColor = isDark ? Colors.white60 : Colors.black54;

    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: TextField(
        key: const Key('global_search_input'),
        controller: _controller,
        focusNode: _focusNode,
        textInputAction: TextInputAction.search,
        cursorColor: AppColors.primary,
        style: const TextStyle(fontSize: 15),
        onChanged: (_) => setState(() {}),
        onSubmitted: _submitSearch,
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          hintText: '搜尋全部漫畫來源...',
          hintStyle: TextStyle(color: hintColor, fontSize: 15),
          contentPadding: const EdgeInsets.symmetric(vertical: 11),
          prefixIcon: Icon(Icons.search_rounded, color: iconColor, size: 20),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 40,
            minHeight: 40,
          ),
          suffixIcon: _controller.text.isNotEmpty
              ? IconButton(
                  key: const Key('global_search_clear_button'),
                  icon: Icon(Icons.close_rounded, color: iconColor, size: 18),
                  onPressed: _clearSearch,
                )
              : null,
        ),
      ),
    );
  }

  Widget _buildSourceFilterAction(
    BuildContext context,
    GlobalSearchState state,
    GlobalSearchNotifier notifier,
    Set<String> disabledIds,
  ) {
    final hasBadge = state.hasFailedProviders || disabledIds.isNotEmpty;
    final badgeColor = state.hasFailedProviders
        ? Colors.redAccent
        : AppColors.primary;

    return IconButton(
      key: const Key('global_search_source_button'),
      tooltip: '搜尋來源',
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.tune_rounded),
          if (hasBadge)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: badgeColor,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
      onPressed: () {
        SearchSourceSheet.show(
          context,
          providerSlots: state.query.isNotEmpty ? state.providerSlots : null,
          onRetryProvider: (providerId) {
            notifier.retryFailedProviders(providerId: providerId);
          },
        );
      },
    );
  }

  Widget _buildStatusBanner(
    BuildContext context,
    GlobalSearchState state,
    GlobalSearchNotifier notifier,
  ) {
    if (state.query.isEmpty ||
        state.isInitialLoading ||
        state.hasInitialFailure) {
      return const SizedBox.shrink();
    }

    if (state.hasLoadingProviders) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
        color: AppColors.primary.withValues(alpha: 0.08),
        child: Row(
          children: [
            const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '正在搜尋來源 (${state.finishedProviderCount}/${state.totalProviderCount})...',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    if (state.hasFailedProviders) {
      return Container(
        key: const Key('global_search_partial_failure_banner'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
        color: Colors.orange.withValues(alpha: 0.12),
        child: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              size: 16,
              color: Colors.orange,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${state.failedProviderCount} 個來源載入失敗',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: () => notifier.retryFailedProviders(),
              child: const Text('重試'),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildBody(
    BuildContext context,
    GlobalSearchState state,
    GlobalSearchNotifier notifier,
  ) {
    if (state.isIdle) {
      return _buildIdleHistoryView(context);
    }

    if (state.isInitialLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: AppColors.primary),
            if (state.totalProviderCount > 0) ...[
              const SizedBox(height: 16),
              Text(
                '正在搜尋來源 (${state.finishedProviderCount}/${state.totalProviderCount})...',
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white60
                      : Colors.black54,
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (state.totalProviderCount == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.layers_clear_rounded,
                size: 48,
                color: Colors.grey,
              ),
              const SizedBox(height: 12),
              const Text('尚未啟用任何全域搜尋來源'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => SearchSourceSheet.show(context),
                child: const Text('選擇搜尋來源'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.hasInitialFailure) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                '搜尋失敗: ${state.errorMessage ?? '未知錯誤'}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => notifier.retryFailedProviders(),
                child: const Text('重試'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: notifier.refresh,
      child: ResponsiveComicGrid(
        key: ValueKey('global_search_grid_${state.query.raw}'),
        scrollKey: PageStorageKey('global_search_scroll_${state.query.raw}'),
        comics: state.items,
        canAutoPrefetch: state.canAutoPrefetch,
        prefetchToken: state.pageBatchCount,
        onPrefetchRequested: () => notifier.loadNextPage(),
        footerState: _resolveFooterState(state, notifier),
        emptyState: const Center(child: Text('沒有找到相關漫畫')),
        onTap: (data) {
          context.push(AppRoutes.details(data.providerId, data.comicId));
        },
      ),
    );
  }

  Widget _buildIdleHistoryView(BuildContext context) {
    final history = ref.watch(searchHistoryProvider);
    final historyNotifier = ref.read(searchHistoryProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (history.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.travel_explore_rounded,
                size: 56,
                color: isDark ? Colors.white24 : Colors.black26,
              ),
              const SizedBox(height: 16),
              const Text(
                '全域跨來源搜尋',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                '搜尋全部啟用的漫畫來源比對結果',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.white54 : Colors.black54,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '最近搜尋',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white60 : Colors.black54,
              ),
            ),
            TextButton(
              onPressed: historyNotifier.clear,
              child: const Text('清除全部'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: history
              .map((term) {
                return InputChip(
                  label: Text(term),
                  onPressed: () => _submitSearch(term),
                  onDeleted: () => historyNotifier.remove(term),
                  deleteIconColor: isDark ? Colors.white54 : Colors.black45,
                );
              })
              .toList(growable: false),
        ),
      ],
    );
  }

  GridFooterState _resolveFooterState(
    GlobalSearchState state,
    GlobalSearchNotifier notifier,
  ) {
    if (state.isLoadingMore) {
      return const GridFooterState.loading();
    }
    if (state.hasAppendFailure) {
      return GridFooterState.error(
        message: state.errorMessage ?? '載入更多失敗',
        onRetry: () => notifier.loadNextPage(isManual: true),
      );
    }
    if (state.isExhausted && state.items.isNotEmpty) {
      return const GridFooterState.exhausted();
    }
    return const GridFooterState.none();
  }
}

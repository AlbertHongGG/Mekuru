import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mekuru/core/routes/app_routes.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/app_bottom_sheet.dart';
import 'package:mekuru/core/widgets/app_search_bar.dart';
import 'package:mekuru/core/widgets/app_sheet_container.dart';
import 'package:mekuru/core/widgets/app_toggle_bottom_sheet.dart';
import 'package:mekuru/core/widgets/comic_grid/comic_grid_footer.dart';
import 'package:mekuru/core/widgets/comic_grid/responsive_comic_grid.dart';
import 'package:mekuru/core/widgets/immersive_scaffold.dart';
import 'package:mekuru/core/widgets/premium_config_header.dart';
import 'package:mekuru/core/widgets/provider_ui_meta.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/search/presentation/providers/global_search_provider.dart';
import 'package:mekuru/features/search/presentation/providers/search_history_provider.dart';
import 'package:mekuru/features/search/presentation/providers/search_source_preference_provider.dart';
import 'package:mekuru/features/search/presentation/widgets/search_empty_state_card.dart';
import 'package:mekuru/features/search/presentation/widgets/search_history_section.dart';

/// 獨立全域搜尋分頁（方案一：編輯感精品卡片流 + 單樹平滑收合）。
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

  void _fillQuery(String term) {
    _controller.text = term;
    _controller.selection = TextSelection.collapsed(offset: term.length);
    _focusNode.requestFocus();
    setState(() {});
  }

  void _clearSearch() {
    _controller.clear();
    ref.read(globalSearchProvider.notifier).clear();
    setState(() {});
  }

  void _openSourceFilterSheet(BuildContext context) {
    AppSheetContainer.show(
      context: context,
      maxHeightFactor: 0.75,
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final registry = ref.watch(providerRegistryProvider);
          final providers = registry.getSearchableProviders();
          final disabledIds = ref.watch(searchSourcePreferenceProvider);
          final prefNotifier =
              ref.read(searchSourcePreferenceProvider.notifier);

          final items = providers
              .map(
                (p) => AppBottomSheetItemData<String>(
                  title: p.providerName,
                  leadingIcon: ProviderUiMeta.iconOf(p.providerId),
                  value: p.providerId,
                ),
              )
              .toList(growable: false);

          final enabledValues = providers
              .map((p) => p.providerId)
              .where((id) => !disabledIds.contains(id))
              .toSet();

          return AppToggleBottomSheet<String>(
            title: '搜尋來源',
            items: items,
            enabledValues: enabledValues,
            onToggle: prefNotifier.toggle,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(globalSearchProvider);
    final notifier = ref.read(globalSearchProvider.notifier);
    final disabledIds = ref.watch(searchSourcePreferenceProvider);
    final isIdle = state.isIdle;

    return ImmersiveScaffold(
      body: Column(
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: isIdle
                ? const PremiumConfigHeader(
                    title: '全域搜尋',
                    subtitle: 'GLOBAL SEARCH',
                    padding: EdgeInsets.fromLTRB(24, 24, 24, 20),
                  )
                : const SizedBox(width: double.infinity),
          ),
          Container(
            height: isIdle ? null : kToolbarHeight,
            padding: EdgeInsets.only(
              left: 16,
              right: 4,
              bottom: isIdle ? 4 : 0,
            ),
            alignment: Alignment.center,
            child: Row(
              children: [
                Expanded(
                  child: AppSearchBar(
                    inputKey: const Key('global_search_input'),
                    clearButtonKey: const Key('global_search_clear_button'),
                    controller: _controller,
                    focusNode: _focusNode,
                    compact: !isIdle,
                    alwaysShowClear: !isIdle,
                    hintText: '搜尋漫畫名稱、作者...',
                    onSubmitted: _submitSearch,
                    onClear: _clearSearch,
                  ),
                ),
                const SizedBox(width: 4),
                _buildSourceFilterAction(context, state, disabledIds),
              ],
            ),
          ),
          _buildStatusIndicator(context, state, notifier),
          Expanded(
            child: _buildBody(context, state, notifier),
          ),
        ],
      ),
    );
  }

  Widget _buildSourceFilterAction(
    BuildContext context,
    GlobalSearchState state,
    Set<String> disabledIds,
  ) {
    final hasBadge = state.hasFailedProviders || disabledIds.isNotEmpty;
    final badgeColor =
        state.hasFailedProviders ? Colors.redAccent : AppColors.primary;

    return IconButton(
      key: const Key('global_search_source_button'),
      tooltip: '搜尋來源',
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.filter_list_rounded),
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
      onPressed: () => _openSourceFilterSheet(context),
    );
  }

  Widget _buildStatusIndicator(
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
      return const LinearProgressIndicator(
        key: Key('global_search_progress_bar'),
        minHeight: 2,
        color: AppColors.primary,
        backgroundColor: Colors.transparent,
      );
    }

    if (state.hasFailedProviders) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return Container(
        key: const Key('global_search_partial_failure_banner'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 16),
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.04),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Colors.redAccent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '部分來源失敗',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: () => notifier.retryFailedProviders(),
              child: const Text('重試', style: TextStyle(fontSize: 12)),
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
      return _buildIdleView();
    }

    if (state.isInitialLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (state.totalProviderCount == 0) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('未啟用任何來源'),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => _openSourceFilterSheet(context),
              child: const Text('選擇來源'),
            ),
          ],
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
              const Icon(Icons.error_outline, size: 44, color: Colors.red),
              const SizedBox(height: 12),
              Text(
                state.errorMessage ?? '搜尋失敗',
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

  Widget _buildIdleView() {
    final history = ref.watch(searchHistoryProvider);
    final historyNotifier = ref.read(searchHistoryProvider.notifier);

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (history.isEmpty)
          const SearchEmptyStateCard()
        else
          SearchHistorySection(
            history: history,
            onSelect: _submitSearch,
            onFill: _fillQuery,
            onRemove: historyNotifier.remove,
            onClearAll: historyNotifier.clear,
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

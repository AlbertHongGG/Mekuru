import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mekuru/core/routes/app_routes.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/app_multi_select_bottom_sheet.dart';
import 'package:mekuru/core/widgets/app_sheet_container.dart';
import 'package:mekuru/core/widgets/comic_grid/comic_grid_footer.dart';
import 'package:mekuru/core/widgets/comic_grid/responsive_comic_grid.dart';
import 'package:mekuru/core/widgets/provider_ui_meta.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/search/presentation/providers/global_search_provider.dart';
import 'package:mekuru/features/search/presentation/providers/search_history_provider.dart';
import 'package:mekuru/features/search/presentation/providers/search_source_preference_provider.dart';

/// 獨立全域搜尋分頁（單一聚合池子，與書庫／探索維持一致極簡設計語言）。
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

  void _openSourceFilterSheet(BuildContext context) {
    AppSheetContainer.show(
      context: context,
      maxHeightFactor: 0.8,
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final registry = ref.watch(providerRegistryProvider);
          final providers = registry.getSearchableProviders();
          final disabledIds = ref.watch(searchSourcePreferenceProvider);
          final prefNotifier =
              ref.read(searchSourcePreferenceProvider.notifier);
          final slots = ref.watch(
            globalSearchProvider.select((s) => s.providerSlots),
          );

          final options = providers
              .map(
                (p) => AppSelectOption<String>(
                  value: p.providerId,
                  label: p.providerName,
                  icon: ProviderUiMeta.iconOf(p.providerId),
                  hasAlert: slots[p.providerId]?.isFailed ?? false,
                ),
              )
              .toList(growable: false);

          final enabledValues = providers
              .map((p) => p.providerId)
              .where((id) => !disabledIds.contains(id))
              .toSet();

          return AppMultiSelectBottomSheet<String>(
            title: '搜尋來源',
            options: options,
            selectedValues: enabledValues,
            onToggle: prefNotifier.toggle,
            onReset: disabledIds.isNotEmpty ? prefNotifier.reset : null,
            resetIcon: Icons.restart_alt_rounded,
            resetTooltip: '全部啟用',
            emptyMessage: '尚無可用來源',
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

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: _buildSearchField(context),
        actions: [
          _buildSourceFilterAction(context, state, disabledIds),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          _buildStatusIndicator(context, state, notifier),
          Expanded(
            child: _buildBody(context, state, notifier),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
          hintText: '搜尋漫畫...',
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
      return _buildIdleHistoryView(context);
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

  Widget _buildIdleHistoryView(BuildContext context) {
    final history = ref.watch(searchHistoryProvider);
    final historyNotifier = ref.read(searchHistoryProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (history.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_rounded,
              size: 48,
              color: isDark ? Colors.white24 : Colors.black26,
            ),
            const SizedBox(height: 12),
            Text(
              '搜尋漫畫',
              style: TextStyle(
                fontSize: 15,
                color: isDark ? Colors.white54 : Colors.black45,
              ),
            ),
          ],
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
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white54 : Colors.black54,
              ),
            ),
            IconButton(
              onPressed: historyNotifier.clear,
              tooltip: '清除紀錄',
              icon: Icon(
                Icons.delete_sweep_rounded,
                size: 20,
                color: isDark ? Colors.white54 : Colors.black54,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 10,
          children: history.map((term) {
            return GestureDetector(
              onTap: () => _submitSearch(term),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 7, 10, 7),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark ? Colors.white24 : Colors.black12,
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      term,
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark ? Colors.white70 : Colors.black87,
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => historyNotifier.remove(term),
                      child: Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: isDark ? Colors.white38 : Colors.black38,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(growable: false),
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

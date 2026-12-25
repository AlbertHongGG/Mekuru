import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/app_bottom_sheet.dart';
import 'package:mekuru/core/widgets/app_multi_select_bottom_sheet.dart';
import 'package:mekuru/core/widgets/comic_grid/comic_grid_footer.dart';
import 'package:mekuru/core/widgets/comic_grid/responsive_comic_grid.dart';
import 'package:mekuru/core/widgets/provider_ui_meta.dart';
import 'package:mekuru/core/widgets/search_dialog.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/explore/domain/models/explore_feed_state.dart';
import 'package:mekuru/features/explore/presentation/providers/explore_provider.dart';
import 'package:mekuru/features/settings/presentation/providers/settings_provider.dart';

class ExplorePage extends ConsumerWidget {
  const ExplorePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exploreSourceId =
        ref.watch(settingsProvider.select((s) => s.exploreSourceId));
    final state = ref.watch(exploreProvider(exploreSourceId));
    final notifier = ref.read(exploreProvider(exploreSourceId).notifier);

    return Scaffold(
      appBar: AppBar(
        title: state.searchQuery.isNotEmpty
            ? Text('搜尋: ${state.searchQuery.raw}')
            : _buildSourceSwitchButton(context, ref, exploreSourceId),
        centerTitle: false,
        actions: [
          _buildFilterAction(context, exploreSourceId, state),
          _buildSearchAction(context, state, notifier),
        ],
      ),
      body: _buildBody(context, exploreSourceId, state, notifier),
    );
  }

  Widget _buildSourceSwitchButton(
    BuildContext context,
    WidgetRef ref,
    String exploreSourceId,
  ) {
    final registry = ref.watch(providerRegistryProvider);
    final providerName =
        registry.findProvider(exploreSourceId)?.providerName ?? exploreSourceId;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      key: const Key('explore_source_switch_button'),
      borderRadius: BorderRadius.circular(12),
      onTap: () => _showSourceBottomSheet(context, ref, exploreSourceId),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.black.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              ProviderUiMeta.iconOf(exploreSourceId),
              size: 18,
              color: ProviderUiMeta.accentColorOf(exploreSourceId),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                providerName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.swap_horiz_rounded,
              size: 18,
              color: isDark ? Colors.white60 : Colors.black54,
            ),
          ],
        ),
      ),
    );
  }

  void _showSourceBottomSheet(
    BuildContext context,
    WidgetRef ref,
    String currentSourceId,
  ) {
    final registry = ref.read(providerRegistryProvider);
    final providers = registry.getExplorableProviders();

    final items = providers
        .map(
          (provider) => AppBottomSheetItemData<String>(
            title: provider.providerName,
            leadingIcon: ProviderUiMeta.iconOf(provider.providerId),
            value: provider.providerId,
          ),
        )
        .toList(growable: false);

    AppBottomSheet.show<String>(
      context: context,
      title: '選擇漫畫來源',
      items: items,
      selectedValue: currentSourceId,
      onItemSelected: (val) {
        ref.read(settingsProvider.notifier).updateExploreSourceId(val);
      },
    );
  }

  Widget _buildFilterAction(
    BuildContext context,
    String currentSourceId,
    ExploreFeedState state,
  ) {
    final filter = state.filter;
    return IconButton(
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.filter_list_rounded),
          if (filter.isActive)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: filter.isExcludeMode
                      ? Colors.redAccent
                      : AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${filter.activeTags.length}',
                  style: const TextStyle(
                    fontSize: 8,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
      onPressed: () {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        showModalBottomSheet(
          context: context,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          builder: (context) => Consumer(
            builder: (context, ref, _) {
              final bottomState = ref.watch(exploreProvider(currentSourceId));
              final bottomNotifier =
                  ref.read(exploreProvider(currentSourceId).notifier);
              return Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: SafeArea(
                  child: AppMultiSelectBottomSheet(
                    title: '標籤過濾',
                    items: bottomState.knownTags,
                    selectedItems: bottomState.filter.activeTags,
                    isExcludeMode: bottomState.filter.isExcludeMode,
                    onToggleItem: bottomNotifier.toggleTag,
                    onToggleMode: bottomNotifier.toggleExcludeMode,
                    onClearAll: bottomNotifier.clearTags,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildSearchAction(
    BuildContext context,
    ExploreFeedState state,
    ExploreNotifier notifier,
  ) {
    return IconButton(
      icon: Icon(
        state.searchQuery.isNotEmpty
            ? Icons.close_rounded
            : Icons.search_rounded,
      ),
      onPressed: () {
        if (state.searchQuery.isNotEmpty) {
          notifier.search('');
        } else {
          showDialog(
            context: context,
            builder: (_) => SearchDialog(
              initialQuery: state.searchQuery.raw,
              hintText: '在探索中搜尋...',
              onSearch: notifier.search,
            ),
          );
        }
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    String sourceId,
    ExploreFeedState state,
    ExploreNotifier notifier,
  ) {
    if (state.isInitialLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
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
                '發生錯誤: ${state.errorMessage ?? '未知錯誤'}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: notifier.loadInitial,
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
        key: ValueKey('explore_grid_${sourceId}_${state.searchQuery.raw}'),
        comics: state.displayComics,
        canAutoPrefetch: state.canAutoPrefetch,
        prefetchToken: state.currentPage,
        onPrefetchRequested: () => notifier.loadNextPage(),
        footerState: _resolveFooterState(state, notifier),
        emptyState: _buildEmptyState(context, state, notifier),
        onTap: (data) {
          context.push('/details/${data.providerId}/${data.comicId}');
        },
      ),
    );
  }

  GridFooterState _resolveFooterState(
    ExploreFeedState state,
    ExploreNotifier notifier,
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
    if (state.isAutoFillPaused) {
      return GridFooterState.autoFillPaused(
        scannedPages: state.consecutiveFilteredEmptyPages,
        onContinue: () => notifier.loadNextPage(isManual: true),
      );
    }
    if (state.isExhausted && state.displayComics.isNotEmpty) {
      return const GridFooterState.exhausted();
    }
    return const GridFooterState.none();
  }

  Widget _buildEmptyState(
    BuildContext context,
    ExploreFeedState state,
    ExploreNotifier notifier,
  ) {
    if (state.isLoadingMore || state.canAutoPrefetch) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: AppColors.primary),
            SizedBox(height: 16),
            Text('正在篩選並載入更多漫畫...'),
          ],
        ),
      );
    }

    if (state.hasAppendFailure) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 44, color: Colors.redAccent),
              const SizedBox(height: 12),
              Text(
                '載入更多失敗: ${state.errorMessage ?? '未知錯誤'}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => notifier.loadNextPage(isManual: true),
                child: const Text('重試'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.isAutoFillPaused) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '已連續掃描 ${state.consecutiveFilteredEmptyPages} 頁無符合篩選條件的漫畫',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed: () => notifier.loadNextPage(isManual: true),
                    child: const Text('繼續載入更多'),
                  ),
                  OutlinedButton(
                    onPressed: notifier.clearTags,
                    child: const Text('清除篩選'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (state.filter.isActive) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('沒有符合目前標籤篩選的漫畫'),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: notifier.clearTags,
              child: const Text('清除篩選'),
            ),
          ],
        ),
      );
    }

    return const Center(child: Text('沒有找到相關漫畫'));
  }
}

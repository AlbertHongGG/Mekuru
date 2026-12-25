import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/app_bottom_sheet.dart';
import 'package:mekuru/core/widgets/app_multi_select_bottom_sheet.dart';
import 'package:mekuru/core/widgets/app_search_bar.dart';
import 'package:mekuru/core/widgets/app_sheet_container.dart';
import 'package:mekuru/core/widgets/comic_grid/comic_grid_footer.dart';
import 'package:mekuru/core/widgets/comic_grid/responsive_comic_grid.dart';
import 'package:mekuru/core/widgets/provider_ui_meta.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/explore/domain/models/explore_feed_state.dart';
import 'package:mekuru/features/explore/presentation/providers/explore_provider.dart';
import 'package:mekuru/features/settings/presentation/providers/settings_provider.dart';

class ExplorePage extends ConsumerStatefulWidget {
  const ExplorePage({super.key});

  @override
  ConsumerState<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends ConsumerState<ExplorePage> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _isSearchOpen = false;

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _openSearch() {
    setState(() => _isSearchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocusNode.requestFocus();
    });
  }

  void _submitSearch(ExploreNotifier notifier, String raw) {
    final trimmed = raw.trim();
    if (_searchController.text != trimmed) {
      _searchController.text = trimmed;
      _searchController.selection =
          TextSelection.collapsed(offset: trimmed.length);
    }
    _searchFocusNode.unfocus();
    notifier.search(trimmed);
  }

  void _closeSearch(ExploreFeedState state, ExploreNotifier notifier) {
    final hadActiveQuery = state.searchQuery.isNotEmpty;
    _searchController.clear();
    _searchFocusNode.unfocus();
    setState(() => _isSearchOpen = false);
    if (hadActiveQuery) {
      notifier.search('');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(
      settingsProvider.select((s) => s.exploreSourceId),
      (previous, next) {
        if (previous != next) {
          _searchController.clear();
          _searchFocusNode.unfocus();
          if (_isSearchOpen) {
            setState(() => _isSearchOpen = false);
          }
        }
      },
    );

    final exploreSourceId =
        ref.watch(settingsProvider.select((s) => s.exploreSourceId));
    final registry = ref.watch(providerRegistryProvider);
    final providerName =
        registry.findProvider(exploreSourceId)?.providerName ?? exploreSourceId;
    final state = ref.watch(exploreProvider(exploreSourceId));
    final notifier = ref.read(exploreProvider(exploreSourceId).notifier);
    final isShowingSearch = _isSearchOpen || state.searchQuery.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: isShowingSearch ? 16 : null,
        title: isShowingSearch
            ? AppSearchBar(
                inputKey: const Key('explore_search_input'),
                clearButtonKey: const Key('explore_search_clear_button'),
                controller: _searchController,
                focusNode: _searchFocusNode,
                compact: true,
                alwaysShowClear: true,
                hintText: '搜尋 $providerName...',
                onSubmitted: (raw) => _submitSearch(notifier, raw),
                onClear: () => _closeSearch(state, notifier),
              )
            : _buildSourceSwitchButton(context, ref, exploreSourceId),
        centerTitle: false,
        actions: [
          _buildFilterAction(context, exploreSourceId, state),
          if (!isShowingSearch)
            IconButton(
              key: const Key('explore_search_open_button'),
              icon: const Icon(Icons.search_rounded),
              onPressed: _openSearch,
            ),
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
      borderRadius: BorderRadius.circular(8),
      onTap: () => _showSourceBottomSheet(context, ref, exploreSourceId),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                providerName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.unfold_more_rounded,
              size: 18,
              color: isDark ? Colors.white54 : Colors.black45,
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
        AppSheetContainer.show(
          context: context,
          maxHeightFactor: 0.8,
          builder: (_) => Consumer(
            builder: (context, ref, _) {
              final bottomState = ref.watch(exploreProvider(currentSourceId));
              final bottomNotifier =
                  ref.read(exploreProvider(currentSourceId).notifier);
              final options = bottomState.knownTags
                  .map((tag) => AppSelectOption<String>(value: tag, label: tag))
                  .toList(growable: false);

              return AppMultiSelectBottomSheet<String>(
                title: '標籤過濾',
                options: options,
                selectedValues: bottomState.filter.activeTags,
                isExcludeMode: bottomState.filter.isExcludeMode,
                onToggle: bottomNotifier.toggleTag,
                onToggleMode: bottomNotifier.toggleExcludeMode,
                onReset: bottomNotifier.clearTags,
                emptyMessage: '尚無標籤資料',
              );
            },
          ),
        );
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

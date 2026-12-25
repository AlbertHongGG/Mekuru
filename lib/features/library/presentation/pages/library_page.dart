import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mekuru/core/notifications/presentation/controllers/notification_controller.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/app_bottom_sheet.dart';
import 'package:mekuru/core/widgets/app_search_bar.dart';
import 'package:mekuru/core/widgets/comic_grid/responsive_comic_grid.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/comic/domain/models/comic_card_data.dart';
import 'package:mekuru/features/library/domain/models/library_sort_mode.dart';
import 'package:mekuru/features/library/presentation/providers/library_provider.dart';
import 'package:mekuru/features/library/presentation/providers/library_update_provider.dart';
import 'package:mekuru/features/library/presentation/widgets/comic_quick_action_sheet.dart';

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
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

  void _submitSearch(String raw) {
    final trimmed = raw.trim();
    if (_searchController.text != trimmed) {
      _searchController.text = trimmed;
      _searchController.selection =
          TextSelection.collapsed(offset: trimmed.length);
    }
    _searchFocusNode.unfocus();
    ref.read(libraryProvider.notifier).setSearchQuery(trimmed);
  }

  void _closeSearch() {
    final hadActiveQuery = ref.read(libraryProvider).searchQuery.isNotEmpty;
    _searchController.clear();
    _searchFocusNode.unfocus();
    setState(() => _isSearchOpen = false);
    if (hadActiveQuery) {
      ref.read(libraryProvider.notifier).setSearchQuery('');
    }
  }
  
  void _showProviderFilterBottomSheet(LibraryState state, ProviderRegistry registry) {
    final items = [
      AppBottomSheetItemData(
        title: '全部來源',
        leadingIcon: Icons.all_inclusive,
        value: 'ALL',
      )
    ];

    for (final providerId in state.availableProviders) {
      String name = providerId;
      try {
        name = registry.getProvider(providerId).providerName;
      } catch (_) {}
      
      items.add(AppBottomSheetItemData(
        title: name,
        leadingIcon: Icons.source,
        value: providerId,
      ));
    }

    AppBottomSheet.show(
      context: context,
      title: '來源篩選',
      items: items,
      selectedValue: state.activeProviderFilter ?? 'ALL',
      onItemSelected: (val) {
        ref.read(libraryProvider.notifier).setProviderFilter(val == 'ALL' ? null : val);
      },
    );
  }

  void _showSortBottomSheet(LibrarySortMode currentSortMode) {
    AppBottomSheet.show(
      context: context,
      title: '排序',
      items: LibrarySortMode.values.map((mode) => AppBottomSheetItemData(
        title: mode.label,
        leadingIcon: mode.icon,
        value: mode,
      )).toList(),
      selectedValue: currentSortMode,
      onItemSelected: (val) {
        ref.read(libraryProvider.notifier).setSortMode(val);
      },
    );
  }

  void _showQuickActionBottomSheet(ComicCardData comic) {
    ComicQuickActionSheet.show(
      context: context,
      comic: comic,
      onViewDetails: () {
        context.push('/details/${comic.providerId}/${comic.comicId}');
      },
      onRemoveFavorite: () async {
        final success = await ref
            .read(libraryProvider.notifier)
            .removeFavorite(comic.providerId, comic.comicId);
        if (mounted) {
          final notif = ref.read(notificationProvider.notifier);
          if (success) {
            notif.showInfo('已從書庫移除');
          } else {
            notif.showError('移除失敗');
          }
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(libraryProvider);
    final registry = ref.watch(providerRegistryProvider);

    final isShowingSearch = _isSearchOpen || state.searchQuery.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: isShowingSearch ? 16 : null,
        title: isShowingSearch
            ? AppSearchBar(
                inputKey: const Key('library_search_input'),
                clearButtonKey: const Key('library_search_clear_button'),
                controller: _searchController,
                focusNode: _searchFocusNode,
                compact: true,
                alwaysShowClear: true,
                hintText: '搜尋書庫...',
                onSubmitted: _submitSearch,
                onClear: _closeSearch,
              )
            : const Text('書庫'),
        centerTitle: false,
        actions: [
          IconButton(
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.filter_list_rounded),
                if (state.activeProviderFilter != null)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            onPressed: () => _showProviderFilterBottomSheet(state, registry),
          ),
          IconButton(
            icon: const Icon(Icons.sort_rounded),
            onPressed: () => _showSortBottomSheet(state.sortMode),
          ),
          if (!isShowingSearch)
            IconButton(
              key: const Key('library_search_open_button'),
              icon: const Icon(Icons.search_rounded),
              onPressed: _openSearch,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Consumer(
              builder: (context, ref, child) {
                final updateState = ref.watch(libraryUpdateProvider);
                if (!updateState.isUpdating) return const SizedBox.shrink();
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
                  color: AppColors.primary.withValues(alpha: 0.1),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Checking for updates (${updateState.completedTasks}/${updateState.totalTasks})...',
                        style: const TextStyle(fontSize: 12, color: AppColors.primary),
                      ),
                    ],
                  ),
                );
              },
            ),
            Expanded(
              child: state.isLoading && state.displayItems.isEmpty
                  ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                  : state.error != null
                      ? Center(child: Text('Error: ${state.error}'))
                      : _buildGridView(state),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGridView(LibraryState state) {
    if (state.displayItems.isEmpty) {
      if (state.rawFavorites.isNotEmpty) {
        return const Center(child: Text('找不到符合篩選條件的漫畫'));
      }
      return const Center(child: Text('書庫空空如也'));
    }

    return RefreshIndicator(
      onRefresh: () async {
        final favorites = state.rawFavorites;
        await ref.read(libraryUpdateProvider.notifier).updateAll(favorites);
      },
      color: AppColors.primary,
      child: ResponsiveComicGrid(
        scrollKey: const PageStorageKey('library_grid_scroll'),
        comics: state.displayItems,
        onTap: (data) {
          context.push('/details/${data.providerId}/${data.comicId}');
        },
        onLongPress: (data) => _showQuickActionBottomSheet(data),
      ),
    );
  }
}

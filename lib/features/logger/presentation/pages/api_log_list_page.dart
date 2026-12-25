import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mekuru/core/routes/app_routes.dart';
import 'package:mekuru/core/widgets/app_confirm_bottom_sheet.dart';
import 'package:mekuru/features/logger/domain/models/api_log_category.dart';
import 'package:mekuru/features/logger/domain/models/api_log_entry.dart';
import 'package:mekuru/features/logger/presentation/providers/api_log_manager.dart';
import 'package:mekuru/features/logger/presentation/widgets/api_log_card.dart';
import 'package:mekuru/features/logger/presentation/widgets/generic_log_viewer_scaffold.dart';
import 'package:mekuru/features/logger/presentation/widgets/lenswise_pill_tab_bar.dart';
import 'package:mekuru/features/logger/presentation/widgets/log_empty_state.dart';

/// API 日誌檢視畫面（1:1 對齊 EquityTracker `ApiLogViewerScreen`）。
class ApiLogListPage extends ConsumerStatefulWidget {
  const ApiLogListPage({super.key});

  @override
  ConsumerState<ApiLogListPage> createState() => _ApiLogListPageState();
}

class _ApiLogListPageState extends ConsumerState<ApiLogListPage> {
  int _selectedTabIndex = 0;
  final List<ApiLogTabConfig> _tabs = ApiLogTabConfig.defaultTabs;

  @override
  Widget build(BuildContext context) {
    final currentTab = _tabs[_selectedTabIndex];
    final currentCategory = currentTab.category;

    final allLogsAsync = ref.watch(apiLogManagerProvider);
    final filteredLogs = ref.watch(filteredApiLogsProvider(currentCategory));
    final isLoading = allLogsAsync.isLoading;

    return GenericLogViewerScaffold<ApiLogEntry>(
      title: null,
      subtitle: null,
      items: filteredLogs,
      isLoading: isLoading,
      headerSlot: LensWisePillTabBar(
        tabs: _tabs,
        selectedIndex: _selectedTabIndex,
        onTabSelected: (index) {
          setState(() {
            _selectedTabIndex = index;
          });
        },
      ),
      emptyState: LogEmptyState(
        title: currentTab.emptyStateTitle,
        description: currentTab.emptyStateDescription,
        icon: currentTab.emptyStateIcon,
      ),
      itemBuilder: (context, item, isDragging) {
        return ApiLogCard(
          entry: item,
          isDragging: isDragging,
          onTap: () {
            context.push(AppRoutes.apiLogDetail, extra: item);
          },
        );
      },
      onDeleteItem: (item) async {
        await ref.read(apiLogManagerProvider.notifier).deleteLog(item);
      },
      onClearAll: () {
        final title = currentCategory == null
            ? 'CLEAR ALL API LOGS'
            : 'CLEAR ${currentTab.tabName.toUpperCase()} LOGS';

        AppConfirmBottomSheet.show(
          context: context,
          title: title,
          confirmText: 'SLIDE TO WIPE',
          onConfirmed: (ctx) async {
            Navigator.pop(ctx);
            await ref
                .read(apiLogManagerProvider.notifier)
                .clearLogsByCategory(currentCategory);
          },
        );
      },
    );
  }
}

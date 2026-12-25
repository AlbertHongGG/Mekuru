import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mekuru/core/routes/app_routes.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/app_switch.dart';
import 'package:mekuru/core/widgets/immersive_scaffold.dart';
import 'package:mekuru/core/widgets/premium_config_header.dart';
import 'package:mekuru/features/backup/presentation/widgets/backup_section.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/search/presentation/widgets/search_source_sheet.dart';
import 'package:mekuru/features/settings/presentation/providers/settings_provider.dart';
import 'package:mekuru/features/settings/presentation/widgets/archive_section.dart';
import 'package:mekuru/features/settings/presentation/widgets/settings_section.dart';
import 'package:mekuru/features/settings/presentation/widgets/settings_tile.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  String _formatGlobalSearchSourcesSummary(
    WidgetRef ref,
    Set<String> disabledIds,
  ) {
    final registry = ref.watch(providerRegistryProvider);
    final allSearchable = registry.getSearchableProviders();
    final enabledCount =
        registry.getSearchableProviders(disabledIds: disabledIds).length;
    if (enabledCount == allSearchable.length) {
      return '全部來源 ($enabledCount)';
    }
    return '已啟用 $enabledCount / ${allSearchable.length} 個來源';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsState = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return ImmersiveScaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: 100),
        children: [
          const PremiumConfigHeader(
            title: '進階設定',
            subtitle: 'SYSTEM CONFIGURATION',
          ),
          SettingsSection(
            title: '系統',
            children: [
              SettingsTile(
                icon: Icons.travel_explore_rounded,
                iconColor: AppColors.primary,
                title: '全域搜尋來源',
                subtitle: _formatGlobalSearchSourcesSummary(
                  ref,
                  settingsState.disabledGlobalSearchProviderIds,
                ),
                onTap: () => SearchSourceSheet.show(context),
              ),
              SettingsTile(
                icon: Icons.dark_mode_rounded,
                iconColor: AppColors.primary,
                title: '深色主題',
                trailing: AppSwitch(
                  value: settingsState.themeMode == ThemeMode.dark,
                  onChanged: (val) {
                    notifier.updateTheme(
                      val ? ThemeMode.dark : ThemeMode.light,
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingsSection(
            title: '日誌與效能',
            children: [
              SettingsTile(
                icon: Icons.developer_board_rounded,
                iconColor: AppColors.primary,
                title: 'APP 系統日誌',
                subtitle: '紀錄系統錯誤與背景事件',
                onTap: () => context.push(AppRoutes.systemLogs),
                trailing: AppSwitch(
                  value: settingsState.enableSystemLogging,
                  onChanged: (val) {
                    notifier.toggleSystemLogging(val);
                  },
                ),
              ),
              SettingsTile(
                icon: Icons.network_ping_rounded,
                iconColor: AppColors.primary,
                title: 'API 網路日誌',
                subtitle: '除錯用，開啟會影響下載效能',
                onTap: () => context.push(AppRoutes.apiLogs),
                trailing: AppSwitch(
                  value: settingsState.enableApiLogging,
                  onChanged: (val) {
                    notifier.toggleApiLogging(val);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const BackupSection(),
          const SizedBox(height: 16),
          const ArchiveSection(),
        ],
      ),
    );
  }
}

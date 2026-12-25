import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/app_sheet_container.dart';
import 'package:mekuru/core/widgets/provider_ui_meta.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/search/domain/models/provider_slot_status.dart';
import 'package:mekuru/features/settings/presentation/providers/settings_provider.dart';

/// 全域搜尋來源管理底部抽屜（同時可供「設定頁」與「搜尋分頁」共用）。
///
/// - 支援勾選／取消勾選參與全域搜尋的漫畫來源（黑名單持久化）。
/// - 當提供 [providerSlots] 時，同步顯示各來源在本次搜尋的筆數、空結果或失敗重試按鈕。
class SearchSourceSheet extends ConsumerWidget {
  final Map<String, ProviderSlotState>? providerSlots;
  final void Function(String providerId)? onRetryProvider;

  const SearchSourceSheet({
    super.key,
    this.providerSlots,
    this.onRetryProvider,
  });

  static void show(
    BuildContext context, {
    Map<String, ProviderSlotState>? providerSlots,
    void Function(String providerId)? onRetryProvider,
  }) {
    AppSheetContainer.show(
      context: context,
      maxHeightFactor: 0.8,
      builder: (_) => SearchSourceSheet(
        providerSlots: providerSlots,
        onRetryProvider: onRetryProvider,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final registry = ref.watch(providerRegistryProvider);
    final providers = registry
        .getAllProviders()
        .where((p) => p.descriptor.defaultEnabledInGlobalSearch)
        .toList(growable: false);
    final disabledIds = ref.watch(
      settingsProvider.select((s) => s.disabledGlobalSearchProviderIds),
    );
    final settingsNotifier = ref.read(settingsProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AppSheetContainer(
      title: '全域搜尋來源',
      headerStyle: AppSheetHeaderStyle.compact,
      trailing: disabledIds.isNotEmpty
          ? TextButton(
              onPressed: settingsNotifier.resetGlobalSearchProviders,
              child: const Text(
                '全部啟用',
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          : null,
      child: Flexible(
        child: Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: providers.map((provider) {
          final id = provider.providerId;
          final isEnabled = !disabledIds.contains(id);
          final slot = providerSlots?[id];
          final subtitle = _buildSubtitle(slot, isEnabled);

          return ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: ProviderUiMeta.accentColorOf(id).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                ProviderUiMeta.iconOf(id),
                color: ProviderUiMeta.accentColorOf(id),
                size: 20,
              ),
            ),
            title: Text(
              provider.providerName,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: isEnabled
                    ? null
                    : (isDark ? Colors.white38 : Colors.black38),
              ),
            ),
            subtitle: subtitle != null
                ? Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: slot?.isFailed == true
                          ? Colors.redAccent
                          : (isDark ? Colors.white54 : Colors.black54),
                    ),
                  )
                : null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (slot?.isFailed == true &&
                    isEnabled &&
                    onRetryProvider != null)
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      onRetryProvider!(id);
                    },
                    child: const Text('重試'),
                  ),
                Checkbox(
                  value: isEnabled,
                  activeColor: AppColors.primary,
                  onChanged: (_) =>
                      settingsNotifier.toggleGlobalSearchProvider(id),
                ),
              ],
            ),
            onTap: () => settingsNotifier.toggleGlobalSearchProvider(id),
          );
        }).toList(growable: false),
            ),
          ),
        ),
      ),
    );
  }

  String? _buildSubtitle(ProviderSlotState? slot, bool isEnabled) {
    if (!isEnabled) return '已停用';
    if (slot == null) return null;

    switch (slot.phase) {
      case ProviderSlotPhase.idle:
        return null;
      case ProviderSlotPhase.loading:
        return '搜尋中...';
      case ProviderSlotPhase.succeeded:
        return '已載入 ${slot.loadedCount} 筆（尚有更多）';
      case ProviderSlotPhase.exhausted:
        return '已載入全部 ${slot.loadedCount} 筆';
      case ProviderSlotPhase.empty:
        return '無符合結果';
      case ProviderSlotPhase.failed:
        return slot.errorMessage ?? '載入失敗';
    }
  }
}

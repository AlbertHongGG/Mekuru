import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mekuru/core/notifications/presentation/controllers/notification_controller.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/app_confirm_bottom_sheet.dart';
import 'package:mekuru/core/widgets/app_section_card.dart';
import 'package:mekuru/features/archive/data/providers/local_provider.dart';
import 'package:mekuru/features/archive/domain/models/archive_task.dart';
import 'package:mekuru/features/archive/presentation/providers/archive_coordinator.dart';
import 'package:mekuru/features/archive/presentation/widgets/archive_empty_state_card.dart';
import 'package:mekuru/features/archive/presentation/widgets/archive_task_action_sheet.dart';
import 'package:mekuru/features/archive/presentation/widgets/archive_task_tile.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';

class ArchivePage extends ConsumerWidget {
  const ArchivePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(archiveCoordinatorProvider);
    final registry = ref.watch(providerRegistryProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final ongoingTasks = tasks.where((t) => t.isOngoing).toList(growable: false);
    final completedTasks =
        tasks.where((t) => t.isCompleted).toList(growable: false);

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 16,
        title: Text(
          '封存',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : Colors.black87,
              ),
        ),
      ),
      body: tasks.isEmpty
          ? const Align(
              alignment: Alignment.topCenter,
              child: ArchiveEmptyStateCard(),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                if (ongoingTasks.isNotEmpty)
                  AppSectionCard(
                    title: '進行中',
                    dividerIndent: 88,
                    headerPadding: const EdgeInsets.only(
                      left: 16,
                      right: 16,
                      bottom: 8,
                      top: 8,
                    ),
                    headerTrailing: Text(
                      '${ongoingTasks.length} 項',
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: isDark ? Colors.white38 : Colors.grey.shade500,
                      ),
                    ),
                    children: [
                      for (final task in ongoingTasks)
                        ArchiveTaskTile(
                          task: task,
                          providerName:
                              _resolveProviderName(registry, task.providerId),
                          onPause: () => ref
                              .read(archiveCoordinatorProvider.notifier)
                              .pauseTask(task.taskId),
                          onResume: () => ref
                              .read(archiveCoordinatorProvider.notifier)
                              .resumeTask(task.taskId),
                          onMoreActions: () =>
                              _showTaskActions(context, ref, task),
                        ),
                    ],
                  ),
                if (completedTasks.isNotEmpty)
                  AppSectionCard(
                    title: '已完成',
                    dividerIndent: 76,
                    headerPadding: EdgeInsets.only(
                      left: 16,
                      right: 16,
                      bottom: 8,
                      top: ongoingTasks.isEmpty ? 8 : 24,
                    ),
                    headerTrailing: Tooltip(
                      message: '清除已完成紀錄',
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _showClearCompletedBottomSheet(context, ref),
                          child: SizedBox(
                            width: 28,
                            height: 28,
                            child: Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: isDark ? Colors.white54 : AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    children: [
                      for (final task in completedTasks)
                        ArchiveTaskTile(
                          task: task,
                          providerName:
                              _resolveProviderName(registry, task.providerId),
                          onTap: () => _openLocalDetails(context, task),
                          onMoreActions: () =>
                              _showTaskActions(context, ref, task),
                        ),
                    ],
                  ),
              ],
            ),
    );
  }

  String _resolveProviderName(ProviderRegistry registry, String providerId) {
    return registry.findProvider(providerId)?.providerName ?? providerId;
  }

  void _openLocalDetails(BuildContext context, ArchiveTask task) {
    context.push('/details/${LocalProvider.providerIdentifier}/${task.taskId}');
  }

  void _showTaskActions(
    BuildContext context,
    WidgetRef ref,
    ArchiveTask task,
  ) {
    final title = task.comicTitle.isNotEmpty ? task.comicTitle : task.comicId;
    final hasLocalDetails =
        task.isCompleted || task.completedChapters > 0;

    ArchiveTaskActionSheet.show(
      context: context,
      title: title,
      onViewDetails: hasLocalDetails
          ? () => _openLocalDetails(context, task)
          : null,
      onRemoveTaskOnly: () async {
        await ref
            .read(archiveCoordinatorProvider.notifier)
            .cancelTask(task.taskId);
        ref.read(notificationProvider.notifier).showInfo('已移除任務紀錄');
      },
      onDeleteComic: () => _showDeleteBottomSheet(context, ref, task),
    );
  }

  void _showClearCompletedBottomSheet(BuildContext context, WidgetRef ref) {
    AppConfirmBottomSheet.show(
      context: context,
      title: '清除已完成任務紀錄',
      confirmText: '滑動以清除',
      onConfirmed: (ctx) async {
        Navigator.pop(ctx);
        await ref
            .read(archiveCoordinatorProvider.notifier)
            .clearCompletedTasks();
        ref.read(notificationProvider.notifier).showInfo('已清除完成的任務紀錄');
      },
    );
  }

  void _showDeleteBottomSheet(
    BuildContext context,
    WidgetRef ref,
    ArchiveTask task,
  ) {
    AppConfirmBottomSheet.show(
      context: context,
      title: '刪除封存任務與漫畫',
      confirmText: '滑動以刪除',
      onConfirmed: (ctx) async {
        Navigator.pop(ctx);
        final notificationCtrl = ref.read(notificationProvider.notifier);
        try {
          await ref
              .read(archiveCoordinatorProvider.notifier)
              .deleteArchivedComic(task.taskId);
          notificationCtrl.showSuccess('已刪除任務與漫畫');
        } catch (_) {
          notificationCtrl.showError('刪除失敗');
        }
      },
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/widgets/app_sheet_action_tile.dart';
import 'package:mekuru/core/widgets/app_sheet_container.dart';

/// 封存任務的更多操作面板（查看本地詳情 / 僅移除紀錄 / 徹底刪除）。
class ArchiveTaskActionSheet extends StatelessWidget {
  final String title;
  final VoidCallback? onViewDetails;
  final VoidCallback onRemoveTaskOnly;
  final VoidCallback onDeleteComic;

  const ArchiveTaskActionSheet({
    super.key,
    required this.title,
    this.onViewDetails,
    required this.onRemoveTaskOnly,
    required this.onDeleteComic,
  });

  static Future<void> show({
    required BuildContext context,
    required String title,
    VoidCallback? onViewDetails,
    required VoidCallback onRemoveTaskOnly,
    required VoidCallback onDeleteComic,
  }) {
    return AppSheetContainer.show(
      context: context,
      builder: (ctx) => ArchiveTaskActionSheet(
        title: title,
        onViewDetails: onViewDetails == null
            ? null
            : () {
                Navigator.pop(ctx);
                onViewDetails();
              },
        onRemoveTaskOnly: () {
          Navigator.pop(ctx);
          onRemoveTaskOnly();
        },
        onDeleteComic: () {
          Navigator.pop(ctx);
          onDeleteComic();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContainer(
      title: title,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onViewDetails != null)
            AppSheetActionTile(
              icon: Icons.menu_book_rounded,
              title: '查看本地詳情',
              onTap: onViewDetails!,
            ),
          AppSheetActionTile(
            icon: Icons.playlist_remove_rounded,
            title: '僅移除任務紀錄',
            onTap: onRemoveTaskOnly,
          ),
          AppSheetActionTile(
            icon: Icons.delete_outline_rounded,
            title: '徹底刪除本地漫畫',
            isDestructive: true,
            onTap: onDeleteComic,
          ),
        ],
      ),
    );
  }
}

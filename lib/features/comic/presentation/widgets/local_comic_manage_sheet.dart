import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/widgets/app_sheet_action_tile.dart';
import 'package:mekuru/core/widgets/app_sheet_container.dart';

/// 本地封存漫畫詳情頁的管理面板（匯出與徹底刪除）。
class LocalComicManageSheet extends StatelessWidget {
  final VoidCallback onExport;
  final VoidCallback onDelete;

  const LocalComicManageSheet({
    super.key,
    required this.onExport,
    required this.onDelete,
  });

  static Future<void> show({
    required BuildContext context,
    required VoidCallback onExport,
    required VoidCallback onDelete,
  }) {
    return AppSheetContainer.show(
      context: context,
      builder: (ctx) => LocalComicManageSheet(
        onExport: () {
          Navigator.pop(ctx);
          onExport();
        },
        onDelete: () {
          Navigator.pop(ctx);
          onDelete();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContainer(
      title: '管理本地封存',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppSheetActionTile(
            icon: Icons.ios_share_rounded,
            title: '匯出漫畫檔案',
            onTap: onExport,
          ),
          AppSheetActionTile(
            icon: Icons.delete_outline_rounded,
            title: '徹底刪除本地封存',
            isDestructive: true,
            onTap: onDelete,
          ),
        ],
      ),
    );
  }
}

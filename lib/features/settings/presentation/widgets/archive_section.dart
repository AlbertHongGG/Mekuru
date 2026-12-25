import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/notifications/presentation/controllers/notification_controller.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/app_section_card.dart';
import 'package:mekuru/features/archive/domain/services/archive_package_service.dart';
import 'package:mekuru/features/archive/presentation/widgets/archive_transfer_dialog.dart';
import 'package:mekuru/features/settings/presentation/widgets/settings_tile.dart';

class ArchiveSection extends ConsumerWidget {
  const ArchiveSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppSectionCard(
      title: '封存與本地書庫',
      children: [
        SettingsTile(
          icon: Icons.archive_rounded,
          iconColor: AppColors.primary,
          title: '匯出本地書庫',
          subtitle: '將所有下載的漫畫匯出為單一檔案',
          onTap: () async {
            final String? selectedDirectory = await FilePicker.getDirectoryPath(
              dialogTitle: '選擇匯出資料夾',
            );
            if (selectedDirectory == null || !context.mounted) return;

            final service = ref.read(archivePackageServiceProvider);
            final result = await runWithArchiveTransferDialog(
              context: context,
              initialMessage: '準備匯出書庫...',
              task: (onProgress) => service.exportFullArchive(
                selectedDirectory,
                onProgress: onProgress,
              ),
            );
            if (!context.mounted) return;

            result.fold(
              (_) => ref
                  .read(notificationProvider.notifier)
                  .showSuccess('書庫匯出完成！'),
              (failure) => ref
                  .read(notificationProvider.notifier)
                  .showError('書庫匯出失敗: ${failure.message}'),
            );
          },
        ),
        SettingsTile(
          icon: Icons.unarchive_rounded,
          iconColor: AppColors.primary,
          title: '匯入本地書庫',
          subtitle: '從 .mekuru_archive 檔案還原',
          onTap: () async {
            final PlatformFile? picked = await FilePicker.pickFile(
              type: FileType.custom,
              allowedExtensions: ['mekuru_archive'],
            );
            if (picked == null || picked.path == null || !context.mounted) {
              return;
            }

            final service = ref.read(archivePackageServiceProvider);
            final result = await runWithArchiveTransferDialog(
              context: context,
              initialMessage: '準備匯入書庫...',
              task: (onProgress) => service.importFullArchive(
                picked.path!,
                onProgress: onProgress,
              ),
            );
            if (!context.mounted) return;

            result.fold(
              (count) => ref
                  .read(notificationProvider.notifier)
                  .showSuccess('本地書庫匯入成功（共 $count 本）！'),
              (failure) => ref
                  .read(notificationProvider.notifier)
                  .showError('匯入失敗: ${failure.message}'),
            );
          },
        ),
        SettingsTile(
          icon: Icons.library_add_rounded,
          iconColor: AppColors.primary,
          title: '匯入單本漫畫',
          subtitle: '從 .mekuru_comic 檔案匯入單本漫畫',
          onTap: () async {
            final PlatformFile? picked = await FilePicker.pickFile(
              type: FileType.custom,
              allowedExtensions: ['mekuru_comic'],
            );
            if (picked == null || picked.path == null || !context.mounted) {
              return;
            }

            final service = ref.read(archivePackageServiceProvider);
            final result = await runWithArchiveTransferDialog(
              context: context,
              initialMessage: '準備匯入漫畫...',
              task: (onProgress) => service.importSingleComic(
                picked.path!,
                onProgress: onProgress,
              ),
            );
            if (!context.mounted) return;

            result.fold(
              (comic) => ref
                  .read(notificationProvider.notifier)
                  .showSuccess('已匯入《${comic.title}》'),
              (failure) => ref
                  .read(notificationProvider.notifier)
                  .showError('漫畫匯入失敗: ${failure.message}'),
            );
          },
        ),
      ],
    );
  }
}

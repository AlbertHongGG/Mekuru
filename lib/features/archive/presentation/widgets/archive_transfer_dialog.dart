import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/features/archive/domain/services/archive_package_service.dart';

/// 顯示非同步封存匯出／匯入進度對話框，並由任務 [Future] 生命週期明確控制開啟與關閉。
Future<Result<T, Failure>> runWithArchiveTransferDialog<T>({
  required BuildContext context,
  required String initialMessage,
  required Future<Result<T, Failure>> Function(
    ArchiveTransferProgressCallback onProgress,
  ) task,
}) async {
  final progressNotifier = ValueNotifier<ArchiveTransferProgress>(
    ArchiveTransferProgress(0.0, initialMessage),
  );
  final navigator = Navigator.of(context, rootNavigator: true);

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) {
      return PopScope(
        canPop: false,
        child: AlertDialog(
          content: ValueListenableBuilder<ArchiveTransferProgress>(
            valueListenable: progressNotifier,
            builder: (_, state, _) {
              final clamped = state.progress.clamp(0.0, 1.0);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(state.message, textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: clamped > 0 ? clamped : null),
                  const SizedBox(height: 8),
                  Text('${(clamped * 100).toStringAsFixed(1)}%'),
                ],
              );
            },
          ),
        ),
      );
    },
  );

  try {
    return await task((progress) {
      progressNotifier.value = progress;
    });
  } catch (e) {
    return Error(BackupFailure(e.toString()));
  } finally {
    if (navigator.canPop()) {
      navigator.pop();
    }
    progressNotifier.dispose();
  }
}

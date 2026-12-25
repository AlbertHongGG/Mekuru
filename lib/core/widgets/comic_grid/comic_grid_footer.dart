import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/theme/app_colors.dart';

/// 漫畫格線尾端狀態的強型別描述，與資料 `SliverGrid` 完全分離渲染。
sealed class GridFooterState {
  const GridFooterState();

  const factory GridFooterState.none() = GridFooterNone;
  const factory GridFooterState.loading({String message}) = GridFooterLoading;
  const factory GridFooterState.error({
    required String message,
    required VoidCallback onRetry,
  }) = GridFooterError;
  const factory GridFooterState.autoFillPaused({
    required int scannedPages,
    required VoidCallback onContinue,
  }) = GridFooterAutoFillPaused;
  const factory GridFooterState.exhausted({String message}) =
      GridFooterExhausted;
}

final class GridFooterNone extends GridFooterState {
  const GridFooterNone();
}

final class GridFooterLoading extends GridFooterState {
  final String message;
  const GridFooterLoading({this.message = '正在載入更多漫畫...'});
}

final class GridFooterError extends GridFooterState {
  final String message;
  final VoidCallback onRetry;

  const GridFooterError({
    required this.message,
    required this.onRetry,
  });
}

final class GridFooterAutoFillPaused extends GridFooterState {
  final int scannedPages;
  final VoidCallback onContinue;

  const GridFooterAutoFillPaused({
    required this.scannedPages,
    required this.onContinue,
  });
}

final class GridFooterExhausted extends GridFooterState {
  final String message;
  const GridFooterExhausted({this.message = '已顯示全部內容'});
}

/// 獨立於資料格線外的頁尾狀態元件，僅於真實處於載入中、失敗、熔斷或終點時呈現。
class ComicGridFooter extends StatelessWidget {
  final GridFooterState state;

  const ComicGridFooter({
    super.key,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mutedColor = isDark ? Colors.white54 : Colors.black45;

    return switch (state) {
      GridFooterNone() => const SizedBox.shrink(),
      GridFooterLoading(:final message) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                message,
                style: TextStyle(fontSize: 13, color: mutedColor),
              ),
            ],
          ),
        ),
      GridFooterError(:final message, :final onRetry) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.redAccent,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    message,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: onRetry,
                  child: const Text('重試'),
                ),
              ],
            ),
          ),
        ),
      GridFooterAutoFillPaused(:final scannedPages, :final onContinue) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '已連續掃描 $scannedPages 頁無符合篩選條件的漫畫',
                style: TextStyle(fontSize: 13, color: mutedColor),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: onContinue,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('繼續載入更多'),
              ),
            ],
          ),
        ),
      GridFooterExhausted(:final message) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
          child: Row(
            children: [
              Expanded(
                child: Divider(
                  color: isDark ? Colors.white12 : Colors.black12,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  message,
                  style: TextStyle(fontSize: 12, color: mutedColor),
                ),
              ),
              Expanded(
                child: Divider(
                  color: isDark ? Colors.white12 : Colors.black12,
                ),
              ),
            ],
          ),
        ),
    };
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/cache/i_comic_cache_manager.dart';
import 'package:mekuru/core/theme/app_colors.dart';
import 'package:mekuru/core/widgets/comic_image.dart';
import 'package:mekuru/features/archive/domain/models/archive_task.dart';

/// 封存分組卡片內的單筆任務列，依任務狀態切換「進行中 4 行等高」與「已完成 2 行精簡」版面。
class ArchiveTaskTile extends StatelessWidget {
  final ArchiveTask task;
  final String providerName;
  final VoidCallback? onTap;
  final VoidCallback? onPause;
  final VoidCallback? onResume;
  final VoidCallback onMoreActions;

  const ArchiveTaskTile({
    super.key,
    required this.task,
    required this.providerName,
    this.onTap,
    this.onPause,
    this.onResume,
    required this.onMoreActions,
  });

  static const _tabularFeatures = [FontFeature.tabularFigures()];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (task.isCompleted) {
      return _buildCompletedTile(context, isDark);
    }
    return _buildOngoingTile(context, isDark);
  }

  Widget _buildOngoingTile(BuildContext context, bool isDark) {
    final title = task.comicTitle.isNotEmpty ? task.comicTitle : task.comicId;
    final secondaryColor = isDark ? Colors.white54 : AppColors.textSecondaryLight;
    final statusColor = _statusColor(task.status, isDark);
    final chapterText = '${task.completedChapters} / ${task.totalChapters} 章';
    final currentChapter = task.activeChapter;
    final isIndeterminate =
        task.status == ArchiveTaskStatus.queued && task.totalChapters == 0;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _buildCover(width: 60, height: 80, isDark: isDark),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 80,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Row 1: 單行標題 + 控制鈕 + 更多按鈕
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : AppColors.textPrimaryLight,
                            ),
                          ),
                        ),
                        if (task.canPause && onPause != null) ...[
                          _buildIconAction(
                            icon: Icons.pause_rounded,
                            tooltip: '暫停',
                            color: isDark ? Colors.white70 : AppColors.primary,
                            onPressed: onPause!,
                          ),
                          const SizedBox(width: 2),
                        ] else if (task.canResume && onResume != null) ...[
                          _buildIconAction(
                            icon: Icons.play_arrow_rounded,
                            tooltip: '繼續',
                            color: isDark ? Colors.white70 : AppColors.primary,
                            onPressed: onResume!,
                          ),
                          const SizedBox(width: 2),
                        ],
                        _buildIconAction(
                          icon: Icons.more_vert_rounded,
                          tooltip: '更多操作',
                          color: secondaryColor,
                          onPressed: onMoreActions,
                        ),
                      ],
                    ),
                    // Row 2: 來源 · 狀態 | 章數進度
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '$providerName · ',
                                    style: TextStyle(color: secondaryColor),
                                  ),
                                  TextSpan(
                                    text: _statusLabel(task.status),
                                    style: TextStyle(
                                      color: statusColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            chapterText,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white70 : AppColors.textPrimaryLight,
                              fontFeatures: _tabularFeatures,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Row 3: 單條 4px 平滑整體進度條
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          minHeight: 4,
                          value: isIndeterminate ? null : task.smoothProgress,
                          backgroundColor: isDark
                              ? Colors.white.withValues(alpha: 0.1)
                              : Colors.black.withValues(alpha: 0.08),
                          valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                        ),
                      ),
                    ),
                    // Row 4: 當前章節 / 錯誤摘要 | 頁數進度
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _buildChapterFooter(
                        currentChapter: currentChapter,
                        secondaryColor: secondaryColor,
                        isDark: isDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChapterFooter({
    required ChapterTask? currentChapter,
    required Color secondaryColor,
    required bool isDark,
  }) {
    if (task.status == ArchiveTaskStatus.error) {
      final errText = (task.errorMessage != null && task.errorMessage!.isNotEmpty)
          ? task.errorMessage!
          : (currentChapter?.errorMessage ?? '下載發生錯誤');
      return Row(
        children: [
          Expanded(
            child: Text(
              errText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.redAccent.shade100 : Colors.red.shade700,
              ),
            ),
          ),
          if (currentChapter != null && currentChapter.totalPages > 0) ...[
            const SizedBox(width: 8),
            Text(
              '${currentChapter.downloadedPages} / ${currentChapter.totalPages} 頁',
              style: TextStyle(
                fontSize: 12,
                color: secondaryColor,
                fontFeatures: _tabularFeatures,
              ),
            ),
          ],
        ],
      );
    }

    if (currentChapter == null) {
      return Text(
        '等待佇列中...',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, color: secondaryColor),
      );
    }

    final hasPages = currentChapter.totalPages > 0;
    return Row(
      children: [
        Expanded(
          child: Text(
            currentChapter.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: secondaryColor),
          ),
        ),
        if (hasPages) ...[
          const SizedBox(width: 8),
          Text(
            '${currentChapter.downloadedPages} / ${currentChapter.totalPages} 頁',
            style: TextStyle(
              fontSize: 12,
              color: secondaryColor,
              fontFeatures: _tabularFeatures,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCompletedTile(BuildContext context, bool isDark) {
    final title = task.comicTitle.isNotEmpty ? task.comicTitle : task.comicId;
    final secondaryColor = isDark ? Colors.white54 : AppColors.textSecondaryLight;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            _buildCover(width: 48, height: 64, isDark: isDark),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : AppColors.textPrimaryLight,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$providerName · 已封存 ${task.totalChapters} 章',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: secondaryColor,
                      fontFeatures: _tabularFeatures,
                    ),
                  ),
                ],
              ),
            ),
            _buildIconAction(
              icon: Icons.more_vert_rounded,
              tooltip: '更多操作',
              color: secondaryColor,
              onPressed: onMoreActions,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCover({
    required double width,
    required double height,
    required bool isDark,
  }) {
    final coverUrl = task.coverUrl.isNotEmpty ? task.coverUrl : null;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: coverUrl == null
          ? Icon(
              Icons.image_not_supported_rounded,
              size: 20,
              color: isDark ? Colors.white30 : Colors.black26,
            )
          : ComicImage(
              imageUrl: coverUrl,
              providerId: task.providerId,
              fit: BoxFit.cover,
              category: CacheCategory.cover,
            ),
    );
  }

  Widget _buildIconAction({
    required IconData icon,
    required String tooltip,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 28,
            height: 28,
            child: Icon(icon, size: 20, color: color),
          ),
        ),
      ),
    );
  }

  String _statusLabel(ArchiveTaskStatus status) {
    switch (status) {
      case ArchiveTaskStatus.downloading:
        return '下載中';
      case ArchiveTaskStatus.queued:
        return '排隊中';
      case ArchiveTaskStatus.paused:
        return '已暫停';
      case ArchiveTaskStatus.completed:
        return '已完成';
      case ArchiveTaskStatus.error:
        return '錯誤';
    }
  }

  Color _statusColor(ArchiveTaskStatus status, bool isDark) {
    switch (status) {
      case ArchiveTaskStatus.downloading:
        return isDark ? const Color(0xFF94A3B8) : AppColors.primary;
      case ArchiveTaskStatus.queued:
        return isDark ? Colors.white54 : AppColors.textSecondaryLight;
      case ArchiveTaskStatus.paused:
        return isDark ? Colors.white38 : Colors.grey.shade500;
      case ArchiveTaskStatus.completed:
        return isDark ? const Color(0xFF6EE7B7) : const Color(0xFF0F766E);
      case ArchiveTaskStatus.error:
        return isDark ? Colors.redAccent.shade100 : Colors.red.shade700;
    }
  }
}

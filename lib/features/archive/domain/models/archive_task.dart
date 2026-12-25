import 'package:freezed_annotation/freezed_annotation.dart';

part 'archive_task.freezed.dart';
part 'archive_task.g.dart';

enum ArchiveTaskStatus {
  @JsonValue('queued') queued,
  @JsonValue('downloading') downloading,
  @JsonValue('paused') paused,
  @JsonValue('completed') completed,
  @JsonValue('error') error,
}

@freezed
abstract class ChapterTask with _$ChapterTask {
  const factory ChapterTask({
    required String chapterId,
    required String title,
    @Default(ArchiveTaskStatus.queued) ArchiveTaskStatus status,
    @Default(0) int totalPages,
    @Default(0) int downloadedPages,
    String? errorMessage,
    DateTime? archivedAt,
  }) = _ChapterTask;

  factory ChapterTask.fromJson(Map<String, dynamic> json) => _$ChapterTaskFromJson(json);
}

@freezed
abstract class ArchiveTask with _$ArchiveTask {
  const ArchiveTask._();

  const factory ArchiveTask({
    required String providerId,
    required String comicId,
    @Default('') String comicTitle,
    @Default('') String coverUrl,
    @Default(ArchiveTaskStatus.queued) ArchiveTaskStatus status,
    @Default({}) Map<String, ChapterTask> chapters,
    String? errorMessage,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) = _ArchiveTask;

  factory ArchiveTask.fromJson(Map<String, dynamic> json) => _$ArchiveTaskFromJson(json);

  String get taskId => '${providerId}_$comicId';

  int get totalChapters => chapters.length;

  int get completedChapters =>
      chapters.values.where((ch) => ch.status == ArchiveTaskStatus.completed).length;

  bool get isCompleted => status == ArchiveTaskStatus.completed;

  bool get isOngoing => status != ArchiveTaskStatus.completed;

  bool get canPause =>
      status == ArchiveTaskStatus.downloading || status == ArchiveTaskStatus.queued;

  bool get canResume =>
      status == ArchiveTaskStatus.paused || status == ArchiveTaskStatus.error;

  /// 取得目前正在處理或待處理的代表章節（下載中 > 錯誤 > 排隊中）。
  ChapterTask? get activeChapter {
    for (final ch in chapters.values) {
      if (ch.status == ArchiveTaskStatus.downloading) return ch;
    }
    for (final ch in chapters.values) {
      if (ch.status == ArchiveTaskStatus.error) return ch;
    }
    for (final ch in chapters.values) {
      if (ch.status == ArchiveTaskStatus.queued) return ch;
    }
    return null;
  }

  double get progress {
    if (totalChapters == 0) return 0.0;
    return completedChapters / totalChapters;
  }

  /// 包含當前進行中章節頁數比例的平滑整體進度（0.0–1.0）。
  double get smoothProgress {
    if (totalChapters == 0) return 0.0;
    if (isCompleted) return 1.0;

    final current = activeChapter;
    double partial = 0.0;
    if (current != null &&
        current.status != ArchiveTaskStatus.completed &&
        current.totalPages > 0) {
      partial = (current.downloadedPages / current.totalPages).clamp(0.0, 1.0);
    }

    return ((completedChapters + partial) / totalChapters).clamp(0.0, 1.0);
  }
  
  int get totalImages => chapters.values.fold(0, (sum, ch) => sum + ch.totalPages);
  int get downloadedImages => chapters.values.fold(0, (sum, ch) => sum + ch.downloadedPages);
  
  double get imageProgress {
    if (totalImages == 0) return 0.0;
    return downloadedImages / totalImages;
  }
}

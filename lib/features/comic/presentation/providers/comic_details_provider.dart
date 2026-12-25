import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/data/providers/repository_providers.dart';
import 'package:mekuru/core/error/failures.dart';
import 'package:mekuru/core/error/result.dart';
import 'package:mekuru/core/notifications/presentation/controllers/notification_controller.dart';
import 'package:mekuru/features/archive/data/providers/local_provider.dart';
import 'package:mekuru/features/archive/domain/services/archive_package_service.dart';
import 'package:mekuru/features/archive/presentation/providers/archive_coordinator.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/chapter_sequence.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/library/data/repositories/user_interaction_repository.dart';
import 'package:mekuru/features/library/domain/models/comic_record.dart';

class ComicDetailsState {
  final bool isLoading;
  final ComicDetail? comic;
  final List<Chapter> chapters; // Invariant: Canonical Chronological Order (1..N)
  final ComicRecord? interaction;
  final String? error;
  final bool isChapterSortDescending;

  ComicDetailsState({
    this.isLoading = true,
    this.comic,
    this.chapters = const [],
    this.interaction,
    this.error,
    this.isChapterSortDescending = true,
  });

  /// Derived view projection based on UI sort preference without mutating the canonical sequence.
  List<Chapter> get displayChapters =>
      ChapterSequence(chapters).toDisplayList(isDescending: isChapterSortDescending);

  ComicDetailsState copyWith({
    bool? isLoading,
    ComicDetail? comic,
    List<Chapter>? chapters,
    ComicRecord? interaction,
    String? error,
    bool? isChapterSortDescending,
  }) {
    return ComicDetailsState(
      isLoading: isLoading ?? this.isLoading,
      comic: comic ?? this.comic,
      chapters: chapters ?? this.chapters,
      interaction: interaction ?? this.interaction,
      error: error ?? this.error,
      isChapterSortDescending:
          isChapterSortDescending ?? this.isChapterSortDescending,
    );
  }
}

class ComicDetailsNotifier extends Notifier<ComicDetailsState> {
  final ({String providerId, String comicId}) arg;

  ComicDetailsNotifier(this.arg);

  @override
  ComicDetailsState build() {
    Future.microtask(loadDetails);
    return ComicDetailsState();
  }

  Future<String?> startArchiveDownload() async {
    if (arg.providerId == LocalProvider.providerIdentifier) return null;
    try {
      await ref
          .read(archiveCoordinatorProvider.notifier)
          .enqueueDownload(arg.providerId, arg.comicId);
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<int?> checkLocalUpdate() async {
    if (arg.providerId != LocalProvider.providerIdentifier) return null;
    try {
      final addedCount = await ref
          .read(archiveCoordinatorProvider.notifier)
          .enqueueUpdate(arg.comicId);
      if (addedCount > 0) {
        await loadDetails();
      }
      return addedCount;
    } catch (_) {
      return null;
    }
  }

  Future<Result<File, Failure>> exportLocalComic(
    String selectedDirectory, {
    ArchiveTransferProgressCallback? onProgress,
  }) async {
    if (arg.providerId != LocalProvider.providerIdentifier) {
      return const Error(BackupFailure('僅支援匯出本地封存漫畫'));
    }
    return ref.read(archivePackageServiceProvider).exportSingleComic(
          arg.comicId,
          selectedDirectory,
          onProgress: onProgress,
        );
  }

  Future<bool> confirmDeleteLocalComic() async {
    if (arg.providerId != LocalProvider.providerIdentifier) return false;
    try {
      await ref
          .read(archiveCoordinatorProvider.notifier)
          .deleteArchivedComic(arg.comicId);
      ref.read(notificationProvider.notifier).showSuccess('本地漫畫已刪除');
      return true;
    } catch (e) {
      ref.read(notificationProvider.notifier).showError('刪除失敗: $e');
      return false;
    }
  }

  Future<void> loadDetails() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final sourceRepo = ref.read(comicRepositoryProvider);
      final interactionRepo = ref.read(userInteractionRepositoryProvider);

      final comicResult =
          await sourceRepo.getComic(arg.providerId, arg.comicId);
      final chapterResult =
          await sourceRepo.getChapters(arg.providerId, arg.comicId);

      final comic = comicResult.getOrThrow();
      final chapters = chapterResult.getOrThrow();

      // Update metadata with canonical chapter list information
      await interactionRepo.updateMetadata(
        arg.providerId,
        comic,
        chapters: chapters,
      );

      // Start watching the interaction stream
      final sub = interactionRepo
          .watchInteraction(providerId: arg.providerId, comicId: arg.comicId)
          .listen((record) {
        state = state.copyWith(interaction: record);
      });
      ref.onDispose(sub.cancel);

      state = state.copyWith(
        isLoading: false,
        comic: comic,
        chapters: chapters,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      ref.read(notificationProvider.notifier).showError('載入漫畫詳情失敗: $e');
    }
  }

  void toggleChapterSort() {
    state = state.copyWith(
      isChapterSortDescending: !state.isChapterSortDescending,
    );
  }

  Future<void> toggleFavorite() async {
    final interactionRepo = ref.read(userInteractionRepositoryProvider);

    final isFavorite = state.interaction?.isFavorite ?? false;
    final newFavoriteStatus = !isFavorite;
    final comic = state.comic;
    if (comic == null) return;

    try {
      await interactionRepo.toggleFavorite(
        providerId: arg.providerId,
        comicId: arg.comicId,
        comic: comic,
        isFavorite: newFavoriteStatus,
      );
      final interaction = await interactionRepo.getInteraction(
        providerId: arg.providerId,
        comicId: arg.comicId,
      );
      state = state.copyWith(interaction: interaction);

      final notif = ref.read(notificationProvider.notifier);
      if (newFavoriteStatus) {
        notif.showSuccess('已加入書庫');
      } else {
        notif.showInfo('已從書庫移除');
      }
    } catch (e) {
      ref.read(notificationProvider.notifier).showError('操作失敗: $e');
    }
  }
}

final comicDetailsProvider = NotifierProvider.autoDispose.family<
    ComicDetailsNotifier,
    ComicDetailsState,
    ({String providerId, String comicId})>(
  ComicDetailsNotifier.new,
);

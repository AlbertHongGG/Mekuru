import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/data/providers/repository_providers.dart';
import 'package:mekuru/features/library/data/repositories/user_interaction_repository.dart';
import 'package:mekuru/features/comic/domain/models/comic_models.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/chapter_sequence.dart';
import 'package:mekuru/core/notifications/presentation/controllers/notification_controller.dart';
import 'package:mekuru/features/library/domain/models/comic_record.dart';
import 'package:mekuru/features/archive/data/providers/local_provider.dart';

import 'package:mekuru/features/archive/domain/managers/local_library_manager.dart';
import 'package:mekuru/features/archive/presentation/providers/archive_provider.dart';
import 'package:mekuru/features/archive/domain/services/archive_backup_service.dart';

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
      isChapterSortDescending: isChapterSortDescending ?? this.isChapterSortDescending,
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

  Future<int?> checkLocalUpdate() async {
    if (arg.providerId != 'local') return null;
    try {
      final libraryManager = ref.read(localLibraryManagerProvider);
      final localComic = await libraryManager.getComic(arg.comicId);
      if (localComic == null) return null;
      
      final originalProviderId = localComic.providerId;
      final addedCount = await ref.read(archiveProvider.notifier).checkUpdate(originalProviderId, arg.comicId);
      
      if (addedCount != null && addedCount > 0) {
         // Reload details to reflect new chapters potentially
         await loadDetails();
      }
      return addedCount;
    } catch (e) {
      return null;
    }
  }

  Future<void> exportLocalComic(String selectedDirectory) async {
    if (arg.providerId != 'local') return;
    
    final libraryManager = ref.read(localLibraryManagerProvider);
    final localComic = await libraryManager.getComic(arg.comicId);
    if (localComic == null) {
      ref.read(notificationProvider.notifier).showError('漫畫不存在');
      return;
    }
    
    final service = ref.read(archiveBackupServiceProvider);
    await service.exportSingleComic(localComic.providerId, arg.comicId, selectedDirectory);
  }

  Future<void> confirmDeleteLocalComic() async {
    if (arg.providerId != LocalProvider.providerIdentifier) return;
    try {
      final libraryManager = ref.read(localLibraryManagerProvider);
      final localComic = await libraryManager.getComic(arg.comicId);
      if (localComic == null) return;
      await libraryManager.deleteComic(localComic.providerId, arg.comicId);
      ref.read(notificationProvider.notifier).showSuccess('本地漫畫已刪除');
    } catch (e) {
      ref.read(notificationProvider.notifier).showError('刪除失敗: $e');
    }
  }

  Future<void> loadDetails() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final sourceRepo = ref.read(comicRepositoryProvider);
      final interactionRepo = ref.read(userInteractionRepositoryProvider);

      final comicResult = await sourceRepo.getComic(arg.providerId, arg.comicId);
      final chapterResult = await sourceRepo.getChapters(arg.providerId, arg.comicId);

      final comic = comicResult.getOrThrow();
      final chapters = chapterResult.getOrThrow();

      // Update metadata with canonical chapter list information
      await interactionRepo.updateMetadata(arg.providerId, comic, chapters: chapters);
      if (!ref.mounted) return;

      // Start watching the interaction stream
      final sub = interactionRepo.watchInteraction(
        providerId: arg.providerId, 
        comicId: arg.comicId
      ).listen((record) {
        if (!ref.mounted) return;
        state = state.copyWith(interaction: record);
      });
      ref.onDispose(() => sub.cancel());

      state = state.copyWith(
        isLoading: false,
        comic: comic,
        chapters: chapters,
      );
    } catch (e) {
      if (!ref.mounted) return;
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
        isFavorite: newFavoriteStatus
      );
      // Re-fetch interaction
      final interaction = await interactionRepo.getInteraction(
        providerId: arg.providerId, 
        comicId: arg.comicId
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

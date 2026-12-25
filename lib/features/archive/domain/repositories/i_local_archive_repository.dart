import 'package:mekuru/core/data/local/models/local_comic_entity.dart';

sealed class ArchiveChangeEvent {
  final String archiveId;
  const ArchiveChangeEvent(this.archiveId);
}

final class ArchiveComicSavedEvent extends ArchiveChangeEvent {
  const ArchiveComicSavedEvent(super.archiveId);
}

final class ArchiveComicDeletedEvent extends ArchiveChangeEvent {
  const ArchiveComicDeletedEvent(super.archiveId);
}

abstract class ILocalArchiveRepository {
  Future<void> saveComic(LocalComicEntity comic);
  Future<List<LocalComicEntity>> getAllComics();
  Future<LocalComicEntity?> getComic(String archiveId);
  Future<bool> hasComic(String archiveId);
  Future<void> deleteComicRecord(String archiveId);
  Stream<ArchiveChangeEvent> watchChanges();
}

import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mekuru/core/data/local/local_storage_providers.dart';
import 'package:mekuru/core/data/local/models/local_comic_entity.dart';
import 'package:mekuru/features/archive/data/sources/archive_storage.dart';
import 'package:mekuru/features/archive/domain/repositories/i_local_archive_repository.dart';

class LocalArchiveRepository implements ILocalArchiveRepository {
  final ILocalArchiveStorage _storage;
  final _eventController = StreamController<ArchiveChangeEvent>.broadcast();

  LocalArchiveRepository(this._storage);

  @override
  Stream<ArchiveChangeEvent> watchChanges() => _eventController.stream;

  @override
  Future<void> saveComic(LocalComicEntity comic) async {
    await _storage.saveComic(comic);
    if (!_eventController.isClosed) {
      _eventController.add(ArchiveComicSavedEvent(comic.archiveId));
    }
  }

  @override
  Future<List<LocalComicEntity>> getAllComics() {
    return _storage.getAllComics();
  }

  @override
  Future<LocalComicEntity?> getComic(String archiveId) {
    return _storage.getComic(archiveId);
  }

  @override
  Future<bool> hasComic(String archiveId) {
    return _storage.hasComic(archiveId);
  }

  @override
  Future<void> deleteComicRecord(String archiveId) async {
    await _storage.deleteComic(archiveId);
    if (!_eventController.isClosed) {
      _eventController.add(ArchiveComicDeletedEvent(archiveId));
    }
  }

  void dispose() {
    _eventController.close();
  }
}

final localArchiveRepositoryProvider = Provider<ILocalArchiveRepository>((ref) {
  final storage = ref.watch(localArchiveStorageProvider);
  final repository = LocalArchiveRepository(storage);
  ref.onDispose(repository.dispose);
  return repository;
});

import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/data/local/models/local_comic_entity.dart';
import 'package:mekuru/core/search/search_query.dart';
import 'package:mekuru/features/archive/data/providers/local_provider.dart';
import 'package:mekuru/features/archive/data/sources/archive_storage.dart';
import 'package:mekuru/features/archive/domain/managers/i_local_library_manager.dart';
import 'package:mekuru/features/comic/data/repositories/comic_source_repository.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/comic/domain/services/comic_search_session.dart';

class _FakeLocalLibraryManager implements ILocalLibraryManager {
  final List<LocalComicEntity> comics;
  _FakeLocalLibraryManager(this.comics);

  @override
  Future<List<LocalComicEntity>> getAllComics() async => comics;

  @override
  Future<LocalComicEntity?> getComic(String comicId) async =>
      comics.where((c) => c.comicId == comicId).firstOrNull;

  @override
  Future<void> saveComic(LocalComicEntity comic) async {}

  @override
  Future<void> deleteComic(String providerId, String comicId) async {}

  @override
  Stream<LibraryChangeEvent> watchLibraryChanges() => const Stream.empty();
}

class _FakeMediaStorage implements IMediaStorage {
  @override
  Future<String> saveImage(
    String providerId,
    String comicId,
    String chapterId,
    int pageIndex,
    Uint8List bytes,
    String ext,
  ) async =>
      '';

  @override
  Future<Uint8List?> readImage(String relativePath) async => null;

  @override
  Future<void> deleteMedia(String providerId, String comicId) async {}

  @override
  Future<String> getBaseDirectory() async => '';

  @override
  Future<String> getComicDirectory(String providerId, String comicId) async =>
      '';
}

void main() {
  final comics = [
    LocalComicEntity(
      providerId: 'copymg',
      comicId: 'c1',
      title: '进击的巨人',
      author: '谏山创',
      coverUrl: 'c1.jpg',
      tags: ['热血'],
      archivedAt: DateTime(2025, 1, 1),
    ),
    LocalComicEntity(
      providerId: 'webtoon',
      comicId: 'c2',
      title: '進擊的番外',
      author: '諫山創',
      coverUrl: 'c2.jpg',
      tags: ['熱血'],
      archivedAt: DateTime(2025, 1, 2),
    ),
    LocalComicEntity(
      providerId: 'manwa',
      comicId: 'c3',
      title: 'Solo Leveling',
      author: 'Chugong',
      coverUrl: 'c3.jpg',
      archivedAt: DateTime(2025, 1, 3),
    ),
  ];

  group('LocalProvider searchComics', () {
    test('matches title and author case-insensitively and returns empty for page > 1',
        () async {
      final provider = LocalProvider(
        _FakeLocalLibraryManager(comics),
        _FakeMediaStorage(),
      );

      final titleRes = (await provider.searchComics('solo', 1)).getOrThrow();
      expect(titleRes.items.map((c) => c.comicId), ['c3']);
      expect(titleRes.hasNext, isFalse);

      final authorRes = (await provider.searchComics('chugong', 1)).getOrThrow();
      expect(authorRes.items.map((c) => c.comicId), ['c3']);

      final page2 = (await provider.searchComics('solo', 2)).getOrThrow();
      expect(page2.items, isEmpty);
      expect(page2.hasNext, isFalse);
    });

    test('finds both Traditional and Simplified archived comics via ComicSearchSession',
        () async {
      final registry = ProviderRegistry()
        ..register(LocalProvider(
          _FakeLocalLibraryManager(comics),
          _FakeMediaStorage(),
        ));
      final repo = ComicSourceRepository(registry);

      final query = SearchQuery.resolved(
        raw: '進擊',
        remoteVariants: const ['進擊', '进击'],
        localVariants: const ['進擊', '进击'],
      );
      final session = ComicSearchSession(
        repository: repo,
        providerId: 'local',
        query: query,
      );

      final outcome = (await session.fetchPage(1)).getOrThrow();
      expect(outcome.paginated.items.map((c) => c.comicId), ['c2', 'c1']);
      expect(outcome.paginated.hasNext, isFalse);
    });
  });
}

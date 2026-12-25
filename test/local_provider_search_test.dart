import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/data/local/models/local_comic_entity.dart';
import 'package:mekuru/core/search/search_query.dart';
import 'package:mekuru/features/archive/data/providers/local_provider.dart';
import 'package:mekuru/features/archive/data/sources/archive_storage.dart';
import 'package:mekuru/features/archive/domain/repositories/i_local_archive_repository.dart';
import 'package:mekuru/features/comic/data/repositories/comic_source_repository.dart';
import 'package:mekuru/features/comic/data/sources/provider_registry.dart';
import 'package:mekuru/features/comic/domain/services/comic_search_session.dart';

class _FakeLocalArchiveRepository implements ILocalArchiveRepository {
  final List<LocalComicEntity> comics;
  _FakeLocalArchiveRepository(this.comics);

  @override
  Future<List<LocalComicEntity>> getAllComics() async => comics;

  @override
  Future<LocalComicEntity?> getComic(String archiveId) async =>
      comics.where((c) => c.archiveId == archiveId).firstOrNull;

  @override
  Future<bool> hasComic(String archiveId) async =>
      comics.any((c) => c.archiveId == archiveId);

  @override
  Future<void> saveComic(LocalComicEntity comic) async {}

  @override
  Future<void> deleteComicRecord(String archiveId) async {}

  @override
  Stream<ArchiveChangeEvent> watchChanges() => const Stream.empty();
}

class _FakeArchiveMediaStorage implements IArchiveMediaStorage {
  @override
  Future<String> saveCover(String archiveId, Uint8List bytes) async => '';

  @override
  Future<String> savePage(
    String archiveId,
    String chapterId,
    int pageIndex,
    Uint8List bytes,
  ) async =>
      '';

  @override
  Future<List<String>> listChapterPages(
    String archiveId,
    String chapterId,
  ) async =>
      const [];

  @override
  Future<Uint8List?> readImage(String relativePath) async => null;

  @override
  Future<void> deleteComicMedia(String archiveId) async {}

  @override
  Future<void> deleteChapterMedia(String archiveId, String chapterId) async {}

  @override
  Future<String> getBaseDirectoryPath() async => '';

  @override
  Future<String> getComicDirectoryPath(String archiveId) async => '';
}

void main() {
  final comics = [
    LocalComicEntity(
      archiveId: 'copymg_c1',
      originProviderId: 'copymg',
      originComicId: 'c1',
      title: '进击的巨人',
      author: '谏山创',
      coverPath: 'copymg_c1/cover.jpg',
      tags: ['热血'],
      archivedAt: DateTime(2025, 1, 1),
    ),
    LocalComicEntity(
      archiveId: 'webtoon_c2',
      originProviderId: 'webtoon',
      originComicId: 'c2',
      title: '進擊的番外',
      author: '諫山創',
      coverPath: 'webtoon_c2/cover.jpg',
      tags: ['熱血'],
      archivedAt: DateTime(2025, 1, 2),
    ),
    LocalComicEntity(
      archiveId: 'manwa_c3',
      originProviderId: 'manwa',
      originComicId: 'c3',
      title: 'Solo Leveling',
      author: 'Chugong',
      coverPath: 'manwa_c3/cover.jpg',
      archivedAt: DateTime(2025, 1, 3),
    ),
  ];

  group('LocalProvider searchComics', () {
    test('matches title and author case-insensitively and returns empty for page > 1',
        () async {
      final provider = LocalProvider(
        _FakeLocalArchiveRepository(comics),
        _FakeArchiveMediaStorage(),
      );

      final titleRes = (await provider.searchComics('solo', 1)).getOrThrow();
      expect(titleRes.items.map((c) => c.comicId), ['manwa_c3']);
      expect(titleRes.hasNext, isFalse);

      final authorRes = (await provider.searchComics('chugong', 1)).getOrThrow();
      expect(authorRes.items.map((c) => c.comicId), ['manwa_c3']);

      final page2 = (await provider.searchComics('solo', 2)).getOrThrow();
      expect(page2.items, isEmpty);
      expect(page2.hasNext, isFalse);
    });

    test('finds both Traditional and Simplified archived comics via ComicSearchSession',
        () async {
      final registry = ProviderRegistry()
        ..register(LocalProvider(
          _FakeLocalArchiveRepository(comics),
          _FakeArchiveMediaStorage(),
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
      expect(
        outcome.paginated.items.map((c) => c.comicId),
        ['webtoon_c2', 'copymg_c1'],
      );
      expect(outcome.paginated.hasNext, isFalse);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/search/search_query.dart';
import 'package:mekuru/features/library/domain/models/comic_record.dart';
import 'package:mekuru/features/library/domain/models/library_filter_criteria.dart';
import 'package:mekuru/features/library/domain/models/library_sort_mode.dart';

void main() {
  group('LibraryFilterCriteria Unit Tests', () {
    final record1 = ComicRecord(
      id: 'p1_1',
      providerId: 'manwa',
      comicId: '1',
      title: 'Solo Leveling',
      coverUrl: 'https://example.com/1.jpg',
      updatedAt: DateTime(2025, 1, 1),
      favoriteAt: DateTime(2025, 1, 10),
    );

    final record2 = ComicRecord(
      id: 'p2_2',
      providerId: 'webtoon',
      comicId: '2',
      title: 'Tower of God',
      coverUrl: 'https://example.com/2.jpg',
      updatedAt: DateTime(2025, 1, 2),
      favoriteAt: DateTime(2025, 1, 5),
    );

    final record3 = ComicRecord(
      id: 'p1_3',
      providerId: 'manwa',
      comicId: '3',
      title: 'God of Highschool',
      coverUrl: 'https://example.com/3.jpg',
      updatedAt: DateTime(2025, 1, 3),
      favoriteAt: DateTime(2025, 1, 8),
    );

    final recordTrad = ComicRecord(
      id: 'p2_4',
      providerId: 'webtoon',
      comicId: '4',
      title: '進擊的巨人',
      coverUrl: 'https://example.com/4.jpg',
      updatedAt: DateTime(2025, 1, 4),
      favoriteAt: DateTime(2025, 1, 11),
    );

    final recordSimp = ComicRecord(
      id: 'p1_5',
      providerId: 'manwa',
      comicId: '5',
      title: '进击的番外',
      coverUrl: 'https://example.com/5.jpg',
      updatedAt: DateTime(2025, 1, 5),
      favoriteAt: DateTime(2025, 1, 12),
    );

    final List<ComicRecord> englishRecords = [record1, record2, record3];
    final List<ComicRecord> allRecords = [
      record1,
      record2,
      record3,
      recordTrad,
      recordSimp,
    ];

    test('should match all records when criteria is empty', () {
      const criteria = LibraryFilterCriteria();
      for (final r in allRecords) {
        expect(criteria.matches(r), isTrue);
      }
      expect(criteria.apply(allRecords).length, equals(5));
    });

    test('should filter by providerId correctly', () {
      const criteria = LibraryFilterCriteria(providerId: 'manwa');
      final result = criteria.apply(englishRecords);
      expect(result.length, equals(2));
      expect(result.every((r) => r.providerId == 'manwa'), isTrue);
    });

    test('should filter by literal searchQuery case-insensitively', () {
      final criteria = LibraryFilterCriteria(
        searchQuery: SearchQuery.literal('god'),
      );
      expect(criteria.matches(record1), isFalse);
      expect(criteria.matches(record2), isTrue);
      expect(criteria.matches(record3), isTrue);
      expect(criteria.apply(englishRecords).length, equals(2));
    });

    test('should match both Traditional and Simplified titles via resolved SearchQuery', () {
      final tradSearch = SearchQuery.resolved(
        raw: '進擊',
        remoteVariants: const ['進擊', '进击'],
        localVariants: const ['進擊', '进击'],
      );
      final criteria = LibraryFilterCriteria(searchQuery: tradSearch);

      final matches = criteria.apply(allRecords);
      expect(matches.map((r) => r.comicId), containsAll(['4', '5']));
      expect(matches.length, equals(2));
    });

    test('should combine providerId and searchQuery filters', () {
      final criteria = LibraryFilterCriteria(
        providerId: 'manwa',
        searchQuery: SearchQuery.literal('god'),
      );
      final result = criteria.apply(englishRecords);
      expect(result.length, equals(1));
      expect(result.first.comicId, equals('3'));
    });

    test('should sort according to LibrarySortMode', () {
      const criteriaAdded = LibraryFilterCriteria(sortMode: LibrarySortMode.added);
      final sortedByAdded = criteriaAdded.apply(englishRecords);
      expect(sortedByAdded[0].comicId, equals('1'));
      expect(sortedByAdded[1].comicId, equals('3'));
      expect(sortedByAdded[2].comicId, equals('2'));

      const criteriaTitle = LibraryFilterCriteria(sortMode: LibrarySortMode.title);
      final sortedByTitle = criteriaTitle.apply(englishRecords);
      expect(sortedByTitle[0].title, equals('God of Highschool'));
      expect(sortedByTitle[1].title, equals('Solo Leveling'));
      expect(sortedByTitle[2].title, equals('Tower of God'));
    });

    test('copyWith should update or clear properties correctly', () {
      final initial = LibraryFilterCriteria(
        providerId: 'manwa',
        searchQuery: SearchQuery.literal('test'),
        sortMode: LibrarySortMode.title,
      );

      final cleared = initial.copyWith(clearProviderFilter: true);
      expect(cleared.providerId, isNull);
      expect(cleared.searchQuery.raw, equals('test'));

      final updatedQuery = initial.copyWith(
        searchQuery: SearchQuery.literal('new'),
      );
      expect(updatedQuery.providerId, equals('manwa'));
      expect(updatedQuery.searchQuery.raw, equals('new'));
    });
  });
}

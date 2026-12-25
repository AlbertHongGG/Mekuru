import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/search/search_query.dart';
import 'package:mekuru/features/comic/domain/models/comic_card_data.dart';
import 'package:mekuru/features/search/domain/services/global_search_ranker.dart';

ComicCardData _card(String providerId, String comicId, String? title) {
  return ComicCardData(
    providerId: providerId,
    comicId: comicId,
    title: title,
    sourceLabel: providerId,
  );
}

void main() {
  const ranker = GlobalSearchRanker();

  group('GlobalSearchRanker', () {
    test('places exact title matches across all providers at the top regardless of rank',
        () {
      final query = SearchQuery.resolved(
        raw: '進擊的巨人',
        remoteVariants: const ['進擊的巨人', '进击的巨人'],
        localVariants: const ['進擊的巨人', '进击的巨人'],
      );

      final ranked = ranker.rank(
        query: query,
        providerOrder: const ['comicwf', 'copymg', 'manwa', 'webtoon'],
        providerBuckets: {
          'comicwf': [
            _card('comicwf', 'c1', '進擊的巨人外傳'), // Tier 1 (prefix)
            _card('comicwf', 'c2', '进击的巨人'), // Tier 0 (exact simplified)
          ],
          'copymg': [
            _card('copymg', 'm1', '進擊的巨人'), // Tier 0 (exact traditional)
            _card('copymg', 'm2', '關於進擊的巨人'), // Tier 2 (contains)
          ],
          'manwa': [
            _card('manwa', 'w1', '進擊的巨人'), // Tier 0 (exact)
          ],
          'webtoon': [
            _card('webtoon', 'wt1', null), // Tier 3 (null title)
          ],
        },
      );

      // Exact matches (Tier 0) come first: copymg#0, manwa#0, comicwf#1
      expect(
        ranked.take(3).map((c) => '${c.providerId}:${c.comicId}').toList(),
        ['copymg:m1', 'manwa:w1', 'comicwf:c2'],
      );
      // Next: Tier 1 prefix, Tier 2 contains, Tier 3 null title
      expect(
        ranked.skip(3).map((c) => '${c.providerId}:${c.comicId}').toList(),
        ['comicwf:c1', 'copymg:m2', 'webtoon:wt1'],
      );
    });

    test('interleaves same-tier items round-robin across providers so no single source floods top',
        () {
      final query = SearchQuery.literal('hero');

      final ranked = ranker.rank(
        query: query,
        providerOrder: const ['p1', 'p2', 'p3'],
        providerBuckets: {
          'p1': [
            _card('p1', '1', 'Hero Academy'),
            _card('p1', '2', 'Hero Zero'),
            _card('p1', '3', 'Hero World'),
          ],
          'p2': [
            _card('p2', '1', 'Hero Returns'),
            _card('p2', '2', 'Hero Saga'),
          ],
          'p3': [
            _card('p3', '1', 'Hero X'),
          ],
        },
      );

      // All are Tier 1 (prefix 'hero'), so strictly round-robined by rank 0, 1, 2
      expect(
        ranked.map((c) => '${c.providerId}:${c.comicId}').toList(),
        ['p1:1', 'p2:1', 'p3:1', 'p1:2', 'p2:2', 'p1:3'],
      );
    });

    test('deduplicates within batch and excludes keys already emitted in previous pages',
        () {
      final query = SearchQuery.literal('one');

      final ranked = ranker.rank(
        query: query,
        providerOrder: const ['p1', 'p2'],
        excludeKeys: const {'p1:old'},
        providerBuckets: {
          'p1': [
            _card('p1', 'old', 'One'),
            _card('p1', 'dup', 'One Piece'),
            _card('p1', 'dup', 'One Piece Duplicate'),
          ],
          'p2': [
            _card('p2', 'new', 'One Punch'),
          ],
        },
      );

      expect(
        ranked.map((c) => '${c.providerId}:${c.comicId}').toList(),
        ['p2:new', 'p1:dup'],
      );
    });
  });
}

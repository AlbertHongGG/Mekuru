import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/features/comic/domain/models/comic_card_data.dart';
import 'package:mekuru/features/explore/domain/models/explore_filter_criteria.dart';

void main() {
  const comicA = ComicCardData(
    providerId: 'p1',
    comicId: '1',
    title: 'A',
    tags: ['熱血', '冒險'],
  );
  const comicB = ComicCardData(
    providerId: 'p1',
    comicId: '2',
    title: 'B',
    tags: ['熱血', '校園'],
  );
  const comicC = ComicCardData(
    providerId: 'p1',
    comicId: '3',
    title: 'C',
    tags: ['戀愛'],
  );
  const allComics = [comicA, comicB, comicC];

  group('ExploreFilterCriteria', () {
    test('returns all items when no active tags are selected', () {
      const criteria = ExploreFilterCriteria();
      expect(criteria.isActive, isFalse);
      expect(criteria.apply(allComics), equals(allComics));
    });

    test('include mode requires comic to contain ALL active tags', () {
      const criteria = ExploreFilterCriteria(
        activeTags: {'熱血', '冒險'},
        isExcludeMode: false,
      );
      expect(criteria.isActive, isTrue);
      expect(criteria.apply(allComics), equals([comicA]));
    });

    test('exclude mode filters out comic containing ANY active tag', () {
      const criteria = ExploreFilterCriteria(
        activeTags: {'熱血', '校園'},
        isExcludeMode: true,
      );
      expect(criteria.apply(allComics), equals([comicC]));
    });

    test('toggleTag, toggleExcludeMode, and clearTags return updated immutable instances', () {
      const initial = ExploreFilterCriteria();
      final withTag = initial.toggleTag('熱血');
      expect(withTag.activeTags, equals({'熱血'}));
      expect(initial.activeTags, isEmpty);

      final excluded = withTag.toggleExcludeMode();
      expect(excluded.isExcludeMode, isTrue);
      expect(excluded.activeTags, equals({'熱血'}));

      final removed = excluded.toggleTag('熱血');
      expect(removed.activeTags, isEmpty);
      expect(removed.isExcludeMode, isTrue);

      final cleared = excluded.clearTags();
      expect(cleared.activeTags, isEmpty);
      expect(cleared.isExcludeMode, isTrue);
    });

    test('value equality compares activeTags set and isExcludeMode', () {
      const c1 = ExploreFilterCriteria(activeTags: {'A', 'B'}, isExcludeMode: true);
      const c2 = ExploreFilterCriteria(activeTags: {'B', 'A'}, isExcludeMode: true);
      const c3 = ExploreFilterCriteria(activeTags: {'A', 'B'}, isExcludeMode: false);

      expect(c1, equals(c2));
      expect(c1.hashCode, equals(c2.hashCode));
      expect(c1, isNot(equals(c3)));
    });
  });
}

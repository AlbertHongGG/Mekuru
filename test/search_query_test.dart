import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/search/search_query.dart';

void main() {
  group('SearchQuery', () {
    test('normalizes whitespace and treats blank strings as empty', () {
      expect(SearchQuery.literal('   ').isEmpty, isTrue);
      expect(SearchQuery.literal('  Solo   Leveling  ').raw, 'Solo Leveling');
    });

    test('empty query matches any text', () {
      const empty = SearchQuery.empty();
      expect(empty.isEmpty, isTrue);
      expect(empty.matchesText('Anything'), isTrue);
      expect(empty.matchesText(''), isTrue);
      expect(empty.matchesAny([null, '']), isTrue);
    });

    test('matchesText matches Traditional, Simplified, and mixed variants case-insensitively', () {
      final query = SearchQuery.resolved(
        raw: '進擊',
        remoteVariants: const ['進擊', '进击'],
        localVariants: const ['進擊', '进击'],
      );

      expect(query.matchesText('進擊的巨人'), isTrue);
      expect(query.matchesText('进击的巨人'), isTrue);
      expect(query.matchesText('火影忍者'), isFalse);
      expect(query.matchesText(''), isFalse);
    });

    test('matchesAny succeeds if any field matches', () {
      final query = SearchQuery.resolved(
        raw: '尾田',
        remoteVariants: const ['尾田'],
        localVariants: const ['尾田'],
      );

      expect(query.matchesAny(['One Piece', '尾田榮一郎']), isTrue);
      expect(query.matchesAny([null, 'Naruto', '岸本齊史']), isFalse);
    });

    test('value equality compares raw and variants', () {
      final q1 = SearchQuery.resolved(
        raw: '進擊',
        remoteVariants: const ['進擊', '进击'],
        localVariants: const ['進擊', '进击'],
      );
      final q2 = SearchQuery.resolved(
        raw: '進擊',
        remoteVariants: const ['進擊', '进击'],
        localVariants: const ['進擊', '进击'],
      );
      final q3 = SearchQuery.literal('進擊');

      expect(q1, equals(q2));
      expect(q1.hashCode, equals(q2.hashCode));
      expect(q1, isNot(equals(q3)));
    });
  });
}

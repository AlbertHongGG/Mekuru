import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/search/chinese_conversion_service.dart';
import 'package:mekuru/core/search/search_query_resolver.dart';

class _StubConversionService implements IChineseConversionService {
  int convertCalls = 0;
  final Map<String, String> tradMap;
  final Map<String, String> simpMap;

  _StubConversionService({
    this.tradMap = const {},
    this.simpMap = const {},
  });

  @override
  bool containsChinese(String text) =>
      RegExp(r'[\u3400-\u4DBF\u4E00-\u9FFF]').hasMatch(text);

  @override
  Future<String> toTraditional(String text) async {
    convertCalls++;
    return tradMap[text] ?? text;
  }

  @override
  Future<String> toSimplified(String text) async {
    convertCalls++;
    return simpMap[text] ?? text;
  }
}

void main() {
  group('SearchQueryResolver', () {
    test('returns empty query for blank input without invoking converter', () async {
      final stub = _StubConversionService();
      final resolver = SearchQueryResolver(stub);

      final query = await resolver.resolve('   \t  ');
      expect(query.isEmpty, isTrue);
      expect(stub.convertCalls, 0);
    });

    test('resolves non-Chinese input directly as single literal variant', () async {
      final stub = _StubConversionService();
      final resolver = SearchQueryResolver(stub);

      final query = await resolver.resolve('  Solo   Leveling ');
      expect(query.raw, 'Solo Leveling');
      expect(query.remoteVariants, ['Solo Leveling']);
      expect(query.localVariants, ['solo leveling']);
      expect(stub.convertCalls, 0);
    });

    test('prioritizes user script first for Traditional and Simplified inputs', () async {
      final stub = _StubConversionService(
        tradMap: {'進擊': '進擊', '进击': '進擊'},
        simpMap: {'進擊': '进击', '进击': '进击'},
      );
      final resolver = SearchQueryResolver(stub);

      final tradQuery = await resolver.resolve('進擊');
      expect(tradQuery.remoteVariants, ['進擊', '进击']);
      expect(tradQuery.localVariants, ['進擊', '进击']);

      final simpQuery = await resolver.resolve('进击');
      expect(simpQuery.remoteVariants, ['进击', '進擊']);
      expect(simpQuery.localVariants, ['进击', '進擊']);
    });

    test('keeps single variant when Traditional and Simplified are identical', () async {
      final stub = _StubConversionService(
        tradMap: {'人': '人'},
        simpMap: {'人': '人'},
      );
      final resolver = SearchQueryResolver(stub);

      final query = await resolver.resolve('人');
      expect(query.remoteVariants, ['人']);
      expect(query.localVariants, ['人']);
    });

    test('caps mixed-script input to 2 remote variants while keeping raw for local matching', () async {
      final stub = _StubConversionService(
        tradMap: {'進击': '進擊'},
        simpMap: {'進击': '进击'},
      );
      final resolver = SearchQueryResolver(stub);

      final query = await resolver.resolve('進击');
      expect(query.raw, '進击');
      expect(query.remoteVariants, ['進擊', '进击']);
      expect(query.localVariants, ['進击', '進擊', '进击']);
      expect(query.matchesText('進击的巨人'), isTrue);
      expect(query.matchesText('進擊的巨人'), isTrue);
      expect(query.matchesText('进击的巨人'), isTrue);
    });

    test('caches resolved queries to avoid redundant conversions', () async {
      final stub = _StubConversionService(
        tradMap: {'進擊': '進擊'},
        simpMap: {'進擊': '进击'},
      );
      final resolver = SearchQueryResolver(stub);

      final q1 = await resolver.resolve('進擊');
      final q2 = await resolver.resolve('  進擊  ');
      expect(q1, equals(q2));
      expect(stub.convertCalls, 2); // Only called once (trad + simp)
    });
  });
}

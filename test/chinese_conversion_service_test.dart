import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/search/chinese_conversion_service.dart';

void main() {
  group('ChineseConversionService', () {
    test('detects CJK basic block tail and Extension A characters', () {
      final service = ChineseConversionService(
        s2tConverter: (t) async => t,
        t2sConverter: (t) async => t,
      );

      expect(service.containsChinese('Solo Leveling 123'), isFalse);
      expect(service.containsChinese('進擊的巨人'), isTrue);
      expect(service.containsChinese('进击的巨人'), isTrue);
      // CJK Extension A (\u3400) & CJK Unified Ideographs tail (\u9FFF)
      expect(service.containsChinese('\u3400'), isTrue);
      expect(service.containsChinese('\u9FA6'), isTrue);
    });

    test('caches conversion results and respects LRU capacity', () async {
      int s2tCalls = 0;
      int t2sCalls = 0;

      final service = ChineseConversionService(
        maxCacheEntries: 2,
        s2tConverter: (t) async {
          s2tCalls++;
          return 'T:$t';
        },
        t2sConverter: (t) async {
          t2sCalls++;
          return 'S:$t';
        },
      );

      expect(await service.toTraditional('进击'), 'T:进击');
      expect(await service.toTraditional('进击'), 'T:进击');
      expect(s2tCalls, 1);

      expect(await service.toSimplified('進擊'), 'S:進擊');
      expect(await service.toSimplified('進擊'), 'S:進擊');
      expect(t2sCalls, 1);

      // Fill and evict oldest entry ('进击')
      await service.toTraditional('海贼');
      await service.toTraditional('火影');
      await service.toTraditional('进击');
      expect(s2tCalls, 4);
    });

    test('gracefully falls back to original text when platform converter throws', () async {
      final service = ChineseConversionService(
        s2tConverter: (_) async => throw StateError('MissingPluginException'),
        t2sConverter: (_) async => throw StateError('MissingPluginException'),
      );

      expect(await service.toTraditional('进击'), '进击');
      expect(await service.toSimplified('進擊'), '進擊');
    });

    test('skips converter entirely for non-Chinese text', () async {
      int calls = 0;
      final service = ChineseConversionService(
        s2tConverter: (t) async {
          calls++;
          return t;
        },
        t2sConverter: (t) async {
          calls++;
          return t;
        },
      );

      expect(await service.toTraditional('Naruto'), 'Naruto');
      expect(await service.toSimplified('One Piece'), 'One Piece');
      expect(calls, 0);
    });
  });
}

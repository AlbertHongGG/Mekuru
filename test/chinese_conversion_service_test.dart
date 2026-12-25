import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/search/chinese_conversion_service.dart';
import 'package:mekuru/core/search/opencc_conversion_engine.dart';

class _FakeConversionEngine implements IChineseConversionEngine {
  final Future<String> Function(String text, ChineseConversionMode mode)
      onConvert;
  int disposeCalls = 0;

  _FakeConversionEngine(this.onConvert);

  @override
  Future<String> convert(String text, ChineseConversionMode mode) {
    return onConvert(text, mode);
  }

  @override
  void dispose() {
    disposeCalls++;
  }
}

void main() {
  group('ChineseConversionService', () {
    test('detects CJK basic block tail and Extension A characters', () {
      final service = ChineseConversionService(
        engine: _FakeConversionEngine((t, _) async => t),
      );

      expect(service.containsChinese('Solo Leveling 123'), isFalse);
      expect(service.containsChinese('進擊的巨人'), isTrue);
      expect(service.containsChinese('进击的巨人'), isTrue);
      // CJK Extension A (\u3400) & CJK Unified Ideographs tail (\u9FA6)
      expect(service.containsChinese('\u3400'), isTrue);
      expect(service.containsChinese('\u9FA6'), isTrue);
    });

    test('caches conversion results per mode and respects LRU capacity',
        () async {
      int s2tCalls = 0;
      int t2sCalls = 0;

      final service = ChineseConversionService(
        maxCacheEntries: 2,
        engine: _FakeConversionEngine((t, mode) async {
          if (mode == ChineseConversionMode.s2t) {
            s2tCalls++;
            return 'T:$t';
          }
          t2sCalls++;
          return 'S:$t';
        }),
      );

      expect(await service.toTraditional('进击'), 'T:进击');
      expect(await service.toTraditional('进击'), 'T:进击');
      expect(s2tCalls, 1);

      expect(await service.toSimplified('進擊'), 'S:進擊');
      expect(await service.toSimplified('進擊'), 'S:進擊');
      expect(t2sCalls, 1);

      // Fill and evict oldest entry ('进击') in s2t cache without affecting t2s cache
      await service.toTraditional('海贼');
      await service.toTraditional('火影');
      await service.toTraditional('进击');
      expect(s2tCalls, 4);

      expect(await service.toSimplified('進擊'), 'S:進擊');
      expect(t2sCalls, 1);
    });

    test('gracefully falls back to original text when engine throws', () async {
      final service = ChineseConversionService(
        engine: _FakeConversionEngine(
          (_, _) async => throw StateError('Native init failed'),
        ),
      );

      expect(await service.toTraditional('进击'), '进击');
      expect(await service.toSimplified('進擊'), '進擊');
    });

    test('skips engine entirely for non-Chinese or empty text', () async {
      int calls = 0;
      final service = ChineseConversionService(
        engine: _FakeConversionEngine((t, _) async {
          calls++;
          return t;
        }),
      );

      expect(await service.toTraditional(''), '');
      expect(await service.toTraditional('Naruto'), 'Naruto');
      expect(await service.toSimplified('One Piece'), 'One Piece');
      expect(calls, 0);
    });

    test('forwards dispose to underlying engine', () {
      final engine = _FakeConversionEngine((t, _) async => t);
      final service = ChineseConversionService(engine: engine);

      service.dispose();
      expect(engine.disposeCalls, 1);
    });
  });
}

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/search/opencc_conversion_engine.dart';

void main() {
  group('OpenCCConversionEngine', () {
    test('lazily initializes and reuses converter handle per mode', () async {
      final createCounts = <ChineseConversionMode, int>{};
      final disposeCounts = <ChineseConversionMode, int>{};

      final engine = OpenCCConversionEngine(
        converterFactory: (mode) async {
          createCounts[mode] = (createCounts[mode] ?? 0) + 1;
          return (
            convert: (text) => '${mode.name}:$text',
            dispose: () {
              disposeCounts[mode] = (disposeCounts[mode] ?? 0) + 1;
            },
          );
        },
      );

      expect(createCounts, isEmpty);

      expect(await engine.convert('进击', ChineseConversionMode.s2t), 's2t:进击');
      expect(await engine.convert('海贼', ChineseConversionMode.s2t), 's2t:海贼');
      expect(createCounts[ChineseConversionMode.s2t], 1);
      expect(createCounts[ChineseConversionMode.t2s], isNull);

      expect(await engine.convert('進擊', ChineseConversionMode.t2s), 't2s:進擊');
      expect(createCounts[ChineseConversionMode.t2s], 1);

      engine.dispose();
      // Idempotent dispose
      engine.dispose();
      expect(disposeCounts[ChineseConversionMode.s2t], 1);
      expect(disposeCounts[ChineseConversionMode.t2s], 1);
    });

    test('deduplicates concurrent initialization calls for the same mode',
        () async {
      int factoryCalls = 0;
      final completer = Completer<OpenCCConverterHandle>();

      final engine = OpenCCConversionEngine(
        converterFactory: (_) {
          factoryCalls++;
          return completer.future;
        },
      );

      final f1 = engine.convert('进击', ChineseConversionMode.s2t);
      final f2 = engine.convert('海贼', ChineseConversionMode.s2t);
      expect(factoryCalls, 1);

      completer.complete((
        convert: (text) => 'T:$text',
        dispose: () {},
      ));

      expect(await Future.wait([f1, f2]), ['T:进击', 'T:海贼']);
      expect(factoryCalls, 1);
    });

    test('recovers on subsequent call after initialization failure', () async {
      int attempts = 0;
      final engine = OpenCCConversionEngine(
        converterFactory: (_) async {
          attempts++;
          if (attempts == 1) {
            throw StateError('temporary asset error');
          }
          return (
            convert: (text) => 'T:$text',
            dispose: () {},
          );
        },
      );

      await expectLater(
        engine.convert('进击', ChineseConversionMode.s2t),
        throwsA(isA<StateError>()),
      );

      expect(await engine.convert('进击', ChineseConversionMode.s2t), 'T:进击');
      expect(attempts, 2);
    });

    test('throws when used after dispose', () async {
      final engine = OpenCCConversionEngine(
        converterFactory: (_) async => (
          convert: (String text) => text,
          dispose: () {},
        ),
      );

      engine.dispose();
      await expectLater(
        engine.convert('进击', ChineseConversionMode.s2t),
        throwsA(isA<StateError>()),
      );
    });

    test('disposes late handle if engine is disposed during initialization',
        () async {
      final completer = Completer<OpenCCConverterHandle>();
      int lateDisposes = 0;

      final engine = OpenCCConversionEngine(
        converterFactory: (_) => completer.future,
      );

      final pendingConvert = engine.convert('进击', ChineseConversionMode.s2t);
      engine.dispose();

      completer.complete((
        convert: (text) => 'T:$text',
        dispose: () => lateDisposes++,
      ));

      await expectLater(pendingConvert, throwsA(isA<StateError>()));
      expect(lateDisposes, 1);
    });
  });
}

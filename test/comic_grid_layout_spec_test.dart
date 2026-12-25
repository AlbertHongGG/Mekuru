import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/widgets/comic_grid/comic_grid_layout_spec.dart';

void main() {
  group('ComicGridLayoutSpec', () {
    test('resolves responsive crossAxisCount breakpoints accurately', () {
      expect(ComicGridLayoutSpec.resolveCrossAxisCount(390), 2);
      expect(ComicGridLayoutSpec.resolveCrossAxisCount(599.9), 2);
      expect(ComicGridLayoutSpec.resolveCrossAxisCount(600), 3);
      expect(ComicGridLayoutSpec.resolveCrossAxisCount(899.9), 3);
      expect(ComicGridLayoutSpec.resolveCrossAxisCount(900), 4);
      expect(ComicGridLayoutSpec.resolveCrossAxisCount(1280), 4);
    });

    test('computes deterministic pure content extent independent of footer', () {
      final spec = ComicGridLayoutSpec.resolve(
        availableWidth: 400,
        devicePixelRatio: 2.0,
        padding: const EdgeInsets.all(12),
        crossAxisSpacing: 8,
        mainAxisSpacing: 12,
        childAspectRatio: 0.75,
      );

      expect(spec.crossAxisCount, 2);
      // (400 - 24 - 8) / 2 = 184
      expect(spec.cardWidth, closeTo(184.0, 0.001));
      // 184 / 0.75 = 245.3333...
      expect(spec.cardHeight, closeTo(184.0 / 0.75, 0.001));

      expect(spec.computeContentExtent(0), 0.0);
      // 1 item -> 1 row: topPadding(12) + cardHeight
      expect(spec.computeContentExtent(1), closeTo(12 + spec.cardHeight, 0.001));
      // 2 items -> still 1 row
      expect(spec.computeContentExtent(2), closeTo(12 + spec.cardHeight, 0.001));
      // 3 items -> 2 rows: topPadding(12) + 2*cardHeight + 1*mainAxisSpacing(12)
      expect(
        spec.computeContentExtent(3),
        closeTo(12 + 2 * spec.cardHeight + 12, 0.001),
      );
    });

    test('computes clamped targetDecodeWidth based on cardWidth and devicePixelRatio', () {
      final phoneSpec = ComicGridLayoutSpec.resolve(
        availableWidth: 400,
        devicePixelRatio: 3.0,
      );
      // 184 * 3 = 552 -> within [240, 720]
      expect(phoneSpec.targetDecodeWidth, 552);

      final lowDpiSpec = ComicGridLayoutSpec.resolve(
        availableWidth: 320,
        devicePixelRatio: 1.0,
      );
      // ~144 * 1 = 144 -> clamped to 240
      expect(lowDpiSpec.targetDecodeWidth, 240);

      final hugeSpec = ComicGridLayoutSpec.resolve(
        availableWidth: 1600,
        devicePixelRatio: 4.0,
      );
      expect(hugeSpec.targetDecodeWidth, 720);
    });

    test('computes sensible cacheExtent from viewportHeight and rowStride', () {
      final spec = ComicGridLayoutSpec.resolve(
        availableWidth: 400,
        devicePixelRatio: 2.0,
      );
      expect(spec.computeCacheExtent(800), closeTo(960.0, 0.001));
      // When viewportHeight is very small, falls back to 2 rows
      expect(spec.computeCacheExtent(100), closeTo(spec.rowStride * 2, 0.001));
    });
  });
}

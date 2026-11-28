import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/features/viewer/domain/models/reading_position.dart';

void main() {
  group('ReadingPosition', () {
    test('start() and bottom() create expected defaults', () {
      const start = ReadingPosition(
        pageIndex: 0,
        pageOffsetRatio: 0.0,
        anchorEdge: ReadingAnchorEdge.top,
      );
      expect(ReadingPosition.start(), start);

      final bottom = ReadingPosition.bottom(12);
      expect(bottom.pageIndex, 12);
      expect(bottom.pageOffsetRatio, 0.0);
      expect(bottom.anchorEdge, ReadingAnchorEdge.bottom);
    });

    test('clampedTo() clamps out-of-bounds index and ratio', () {
      const pos = ReadingPosition(
        pageIndex: 99,
        pageOffsetRatio: 1.8,
        anchorEdge: ReadingAnchorEdge.top,
      );
      final clamped = pos.clampedTo(10);
      expect(clamped.pageIndex, 9);
      expect(clamped.pageOffsetRatio, 1.0);
      expect(clamped.anchorEdge, ReadingAnchorEdge.top);

      expect(pos.clampedTo(0), ReadingPosition.start());
    });

    test('clampedTo() forces ratio to 0.0 for bottom anchor', () {
      const pos = ReadingPosition(
        pageIndex: 5,
        pageOffsetRatio: 0.4,
        anchorEdge: ReadingAnchorEdge.bottom,
      );
      final clamped = pos.clampedTo(10);
      expect(clamped.pageIndex, 5);
      expect(clamped.pageOffsetRatio, 0.0);
      expect(clamped.anchorEdge, ReadingAnchorEdge.bottom);
    });

    test('JSON round-trip preserves all fields', () {
      const original = ReadingPosition(
        pageIndex: 7,
        pageOffsetRatio: 0.35,
        anchorEdge: ReadingAnchorEdge.bottom,
      );
      final decoded = ReadingPosition.fromJson(original.toJson());
      expect(decoded, original);
    });
  });
}

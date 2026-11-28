import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/features/viewer/domain/models/reading_position.dart';
import 'package:mekuru/features/viewer/presentation/widgets/viewer_viewport_plan.dart';

void main() {
  group('ViewerViewportPlan', () {
    test('resolves to standard when starting at page 0 with 0 offset', () {
      final plan = ViewerViewportPlan.resolve(
        totalPages: 10,
        initialPosition: ReadingPosition.start(),
      );

      expect(plan.mode, ViewportAnchorMode.standard);
      expect(plan.usesCenterSliver, isFalse);
      expect(plan.viewportAnchor, 0.0);
      expect(plan.reverseItemCount, 0);
      expect(plan.forwardItemCount, 10);
      expect(plan.forwardItemToPageIndex(3), 3);
      expect(plan.needsDeferredOffsetJump, isFalse);
    });

    test('resolves to topAnchored when resuming mid-chapter', () {
      final plan = ViewerViewportPlan.resolve(
        totalPages: 10,
        initialPosition: const ReadingPosition(
          pageIndex: 4,
          pageOffsetRatio: 0.25,
          anchorEdge: ReadingAnchorEdge.top,
        ),
      );

      expect(plan.mode, ViewportAnchorMode.topAnchored);
      expect(plan.usesCenterSliver, isTrue);
      expect(plan.viewportAnchor, 0.0);
      expect(plan.reverseItemCount, 4);
      expect(plan.forwardItemCount, 6);
      expect(plan.reverseItemToPageIndex(0), 3);
      expect(plan.reverseItemToPageIndex(3), 0);
      expect(plan.forwardItemToPageIndex(0), 4);
      expect(plan.forwardItemToPageIndex(5), 9);
      expect(plan.needsDeferredOffsetJump, isTrue);
    });

    test('resolves to bottomAnchored when ReadingAnchorEdge.bottom', () {
      final plan = ViewerViewportPlan.resolve(
        totalPages: 10,
        initialPosition: ReadingPosition.bottom(9),
      );

      expect(plan.mode, ViewportAnchorMode.bottomAnchored);
      expect(plan.usesCenterSliver, isTrue);
      expect(plan.viewportAnchor, 1.0);
      expect(plan.reverseItemCount, 10);
      expect(plan.forwardItemCount, 0);
      expect(plan.reverseItemToPageIndex(0), 9);
      expect(plan.reverseItemToPageIndex(9), 0);
      expect(plan.needsDeferredOffsetJump, isFalse);
    });

    test('resolves single-page chapter with bottom edge to standard', () {
      final plan = ViewerViewportPlan.resolve(
        totalPages: 1,
        initialPosition: ReadingPosition.bottom(0),
      );

      expect(plan.mode, ViewportAnchorMode.standard);
      expect(plan.forwardItemCount, 1);
    });
  });
}

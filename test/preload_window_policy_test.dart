import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/features/viewer/domain/services/preload_window_policy.dart';

void main() {
  const policy = PreloadWindowPolicy();

  test('uses default ahead counts when averagePageHeight is unknown', () {
    expect(
      policy.computePrimeAheadCount(viewportHeight: 800, averagePageHeight: null),
      6,
    );
    expect(
      policy.computeDiskAheadCount(viewportHeight: 800, averagePageHeight: null),
      15,
    );
  });

  test('adapts ahead counts to short slices vs tall pages within clamp bounds', () {
    // Short slices (250px): 800 * 3.5 / 250 = 11.2 -> 12, 800 * 8 / 250 = 25.6 -> clamped 24
    expect(
      policy.computePrimeAheadCount(viewportHeight: 800, averagePageHeight: 250),
      12,
    );
    expect(
      policy.computeDiskAheadCount(viewportHeight: 800, averagePageHeight: 250),
      24,
    );

    // Tall pages (2000px): 800 * 3.5 / 2000 = 1.4 -> clamped 4, 800 * 8 / 2000 = 3.2 -> clamped 10
    expect(
      policy.computePrimeAheadCount(viewportHeight: 800, averagePageHeight: 2000),
      4,
    );
    expect(
      policy.computeDiskAheadCount(viewportHeight: 800, averagePageHeight: 2000),
      10,
    );
  });

  test('assigns correct stages and priorities across window at start of chapter', () {
    final plan = policy.buildPlan(
      currentIndex: 0,
      totalPages: 30,
      viewportHeight: 800,
    );

    expect(plan.targets[0]?.priority, PreloadPriority.critical);
    expect(plan.targets[0]?.targetStage, PageReadyStage.memoryPrimed);

    // 1..3 immediate + memoryPrimed
    for (int i = 1; i <= 3; i++) {
      expect(plan.targets[i]?.priority, PreloadPriority.immediate);
      expect(plan.targets[i]?.targetStage, PageReadyStage.memoryPrimed);
    }

    // 4..6 high + memoryPrimed
    for (int i = 4; i <= 6; i++) {
      expect(plan.targets[i]?.priority, PreloadPriority.high);
      expect(plan.targets[i]?.targetStage, PageReadyStage.memoryPrimed);
    }

    // 7..10 medium + diskCached
    for (int i = 7; i <= 10; i++) {
      expect(plan.targets[i]?.priority, PreloadPriority.medium);
      expect(plan.targets[i]?.targetStage, PageReadyStage.diskCached);
    }

    // 11..15 low + diskCached
    for (int i = 11; i <= 15; i++) {
      expect(plan.targets[i]?.priority, PreloadPriority.low);
      expect(plan.targets[i]?.targetStage, PageReadyStage.diskCached);
    }

    expect(plan.targets.containsKey(16), isFalse);
  });

  test('includes behind prime pages in middle of chapter without stealing forward priority', () {
    final plan = policy.buildPlan(
      currentIndex: 5,
      totalPages: 30,
      viewportHeight: 800,
    );

    expect(plan.targets[4]?.priority, PreloadPriority.low);
    expect(plan.targets[4]?.targetStage, PageReadyStage.memoryPrimed);
    expect(plan.targets[3]?.priority, PreloadPriority.low);
    expect(plan.targets[3]?.targetStage, PageReadyStage.memoryPrimed);
    expect(plan.targets.containsKey(2), isFalse);
  });

  test('handles empty pages and end-of-chapter boundaries safely', () {
    final emptyPlan = policy.buildPlan(
      currentIndex: 0,
      totalPages: 0,
      viewportHeight: 800,
    );
    expect(emptyPlan.targets, isEmpty);

    final endPlan = policy.buildPlan(
      currentIndex: 9,
      totalPages: 10,
      viewportHeight: 800,
    );
    expect(endPlan.targets.keys.every((k) => k >= 0 && k < 10), isTrue);
    expect(endPlan.targets.containsKey(9), isTrue);
    expect(endPlan.targets.containsKey(8), isTrue);
    expect(endPlan.targets.containsKey(7), isTrue);
  });
}

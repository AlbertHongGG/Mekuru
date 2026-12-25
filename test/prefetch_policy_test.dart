import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/features/explore/domain/services/prefetch_policy.dart';

void main() {
  const policy = PrefetchPolicy(
    prefetchViewportRatio: 1.5,
    minPrefetchRows: 3,
  );

  group('PrefetchPolicy', () {
    test('does not trigger when viewportHeight is not laid out yet', () {
      final decision = policy.evaluate(const ViewportPrefetchMetrics(
        viewportHeight: 0,
        scrollOffset: 0,
        contentExtent: 0,
        rowStride: 250,
        itemCount: 0,
      ));

      expect(decision.shouldPrefetch, isFalse);
      expect(decision.reason, PrefetchTriggerReason.none);
    });

    test('triggers underflow when itemCount is 0 (e.g. filtered empty)', () {
      final decision = policy.evaluate(const ViewportPrefetchMetrics(
        viewportHeight: 800,
        scrollOffset: 0,
        contentExtent: 0,
        rowStride: 250,
        itemCount: 0,
      ));

      expect(decision.shouldPrefetch, isTrue);
      expect(decision.reason, PrefetchTriggerReason.underflow);
    });

    test('triggers underflow when content does not fill viewport plus prefetch buffer', () {
      // viewport = 800, buffer = 1200 -> needs > 2000px to avoid underflow
      final decision = policy.evaluate(const ViewportPrefetchMetrics(
        viewportHeight: 800,
        scrollOffset: 0,
        contentExtent: 1800,
        rowStride: 250,
        itemCount: 14,
      ));

      expect(decision.shouldPrefetch, isTrue);
      expect(decision.reason, PrefetchTriggerReason.underflow);
    });

    test('does not trigger at top when real content comfortably exceeds viewport + buffer', () {
      // content = 3800, viewport = 800, threshold = 1200 -> remaining = 3000 > 1200
      final decision = policy.evaluate(const ViewportPrefetchMetrics(
        viewportHeight: 800,
        scrollOffset: 0,
        contentExtent: 3800,
        rowStride: 250,
        itemCount: 30,
      ));

      expect(decision.shouldPrefetch, isFalse);
      expect(decision.reason, PrefetchTriggerReason.none);
      expect(decision.remainingContentExtent, closeTo(3000, 0.001));
    });

    test('triggers lookahead well before reaching bottom of real content', () {
      // content = 3800, viewport = 800, threshold = 1200
      // scrollOffset = 1800 -> remaining = 3800 - (1800 + 800) = 1200 <= 1200
      final decision = policy.evaluate(const ViewportPrefetchMetrics(
        viewportHeight: 800,
        scrollOffset: 1800,
        contentExtent: 3800,
        rowStride: 250,
        itemCount: 30,
      ));

      expect(decision.shouldPrefetch, isTrue);
      expect(decision.reason, PrefetchTriggerReason.lookahead);
      expect(decision.remainingContentExtent, closeTo(1200, 0.001));
    });

    test('respects minPrefetchRows floor when viewport height is small relative to tall rows', () {
      // viewport = 400 -> viewportBuffer = 600
      // rowStride = 300, minPrefetchRows = 3 -> rowBuffer = 900 -> threshold = 900
      final threshold = policy.computeTriggerThreshold(
        viewportHeight: 400,
        rowStride: 300,
      );
      expect(threshold, closeTo(900, 0.001));

      // content = 2000, scroll = 750, viewport = 400 -> remaining = 850 <= 900
      final decision = policy.evaluate(const ViewportPrefetchMetrics(
        viewportHeight: 400,
        scrollOffset: 750,
        contentExtent: 2000,
        rowStride: 300,
        itemCount: 12,
      ));
      expect(decision.shouldPrefetch, isTrue);
      expect(decision.reason, PrefetchTriggerReason.lookahead);
    });
  });
}

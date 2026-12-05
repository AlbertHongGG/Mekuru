import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/features/viewer/presentation/coordinators/viewer_gesture_coordinator.dart';

void main() {
  group('ViewerGestureCoordinator', () {
    test('tapping while idle toggles UI', () {
      int toggleCount = 0;
      final coordinator =
          ViewerGestureCoordinator(onToggleUI: () => toggleCount++);

      final intent = coordinator.handleTap();

      expect(intent, ViewerTapIntent.toggleOverlay);
      expect(toggleCount, 1);
      expect(coordinator.isNextTapSuppressed, isFalse);
    });

    test('tapping to brake ballistic scroll suppresses UI toggle once', () {
      int toggleCount = 0;
      final coordinator =
          ViewerGestureCoordinator(onToggleUI: () => toggleCount++);

      // 1. PointerDown brakes scrolling
      coordinator.onScrollBraked();
      expect(coordinator.isNextTapSuppressed, isTrue);

      // 2. PointerUp resolves as tap -> classified as brakeScroll, UI stays hidden
      final brakeIntent = coordinator.handleTap();
      expect(brakeIntent, ViewerTapIntent.brakeScroll);
      expect(toggleCount, 0);
      expect(coordinator.isNextTapSuppressed, isFalse);

      // 3. Subsequent tap while idle -> toggles UI normally
      final nextIntent = coordinator.handleTap();
      expect(nextIntent, ViewerTapIntent.toggleOverlay);
      expect(toggleCount, 1);
    });

    test('handleTapCancel clears suppression so next idle tap works', () {
      int toggleCount = 0;
      final coordinator =
          ViewerGestureCoordinator(onToggleUI: () => toggleCount++);

      coordinator.onScrollBraked();
      expect(coordinator.isNextTapSuppressed, isTrue);

      // User started dragging after braking, so tap recognizer cancels
      coordinator.handleTapCancel();
      expect(coordinator.isNextTapSuppressed, isFalse);

      // Next idle tap must work
      final intent = coordinator.handleTap();
      expect(intent, ViewerTapIntent.toggleOverlay);
      expect(toggleCount, 1);
    });
  });
}

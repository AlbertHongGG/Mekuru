import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/features/viewer/domain/models/reading_position.dart';
import 'package:mekuru/features/viewer/presentation/coordinators/viewer_scroll_tracker.dart';

void main() {
  testWidgets('ViewerScrollTracker tracks top, middle ratio, and bottom anchor',
      (WidgetTester tester) async {
    final scrollController = ScrollController();
    final activeKeys = <int, GlobalKey>{};
    int visibleIndex = 0;
    ReadingPosition? savedPosition;

    final tracker = ViewerScrollTracker(
      scrollController: scrollController,
      activeKeys: activeKeys,
      getTotalPages: () => 10,
      onVisibleIndexChanged: (idx) => visibleIndex = idx,
      onSaveProgress: (pos) => savedPosition = pos,
      saveDebounceDuration: const Duration(milliseconds: 50),
      initialPosition: ReadingPosition.start(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 600,
            child: ListView.builder(
              controller: scrollController,
              itemCount: 10,
              itemExtent: 500,
              itemBuilder: (context, index) {
                final key = activeKeys.putIfAbsent(index, () => GlobalKey());
                return Container(
                  key: key,
                  color: index.isEven ? Colors.blue : Colors.red,
                );
              },
            ),
          ),
        ),
      ),
    );

    // 1. At top: pixels == 0
    tracker.onScroll();
    expect(visibleIndex, 0);
    tracker.saveNow();
    expect(savedPosition, ReadingPosition.start());

    // 2. Scroll to middle of page 2 (2 * 500 + 250 = 1250)
    scrollController.jumpTo(1250);
    await tester.pump();
    tracker.onScroll();
    tracker.saveNow();
    expect(savedPosition?.pageIndex, 2);
    expect(savedPosition?.anchorEdge, ReadingAnchorEdge.top);
    expect(savedPosition?.pageOffsetRatio, closeTo(0.5, 0.01));

    // 3. Scroll to the very bottom -> must record ReadingAnchorEdge.bottom
    scrollController.jumpTo(scrollController.position.maxScrollExtent);
    await tester.pump();
    tracker.onScroll();
    expect(visibleIndex, 9);
    tracker.saveNow();
    expect(savedPosition, ReadingPosition.bottom(9));

    tracker.dispose();
    scrollController.dispose();
  });
}

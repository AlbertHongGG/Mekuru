import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/viewer/domain/models/reading_position.dart';
import 'package:mekuru/features/viewer/presentation/widgets/webtoon_viewport.dart';

void main() {
  List<ComicPage> buildPages(int count) => List.generate(
        count,
        (i) => ComicPage(index: i, imageUrl: 'https://example.com/$i.jpg'),
      );

  testWidgets(
      'bottomAnchored aligns short last page to bottom of viewport without black gap',
      (WidgetTester tester) async {
    final pages = buildPages(5);
    // Pages 0..3 are 500px each, last page (4) is only 150px (< 600px viewport)
    final heights = [500.0, 500.0, 500.0, 500.0, 150.0];
    final itemKeys = <int, GlobalKey>{};

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 600,
            child: WebtoonViewport(
              pages: pages,
              providerId: 'test',
              initialPosition: ReadingPosition.bottom(4),
              onVisibleIndexChanged: (_) {},
              onSaveProgress: (_) {},
              tileBuilder: (context, index, itemKey, screenWidth,
                  estimatedHeight, onResolved, onFailed) {
                itemKeys[index] = itemKey as GlobalKey;
                onResolved(index, heights[index]);
                return SizedBox(
                  key: itemKey,
                  width: screenWidth,
                  height: heights[index],
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final lastBox =
        itemKeys[4]!.currentContext!.findRenderObject() as RenderBox;
    final lastBottom =
        lastBox.localToGlobal(Offset(0, lastBox.size.height)).dy;

    // Last page's bottom must sit flush at viewport bottom (600.0), zero black gap!
    expect(lastBottom, closeTo(600.0, 0.5));

    final prevBox =
        itemKeys[3]!.currentContext!.findRenderObject() as RenderBox;
    final prevBottom =
        prevBox.localToGlobal(Offset(0, prevBox.size.height)).dy;
    expect(prevBottom, closeTo(450.0, 0.5));
  });

  testWidgets(
      'topAnchored on short last page automatically switches to bottomAnchored',
      (WidgetTester tester) async {
    final pages = buildPages(5);
    final heights = [500.0, 500.0, 500.0, 500.0, 150.0];
    final itemKeys = <int, GlobalKey>{};

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 600,
            child: WebtoonViewport(
              pages: pages,
              providerId: 'test',
              // Simulates legacy/migrated position pointing to last page with top edge
              initialPosition: const ReadingPosition(
                pageIndex: 4,
                pageOffsetRatio: 0.0,
                anchorEdge: ReadingAnchorEdge.top,
              ),
              onVisibleIndexChanged: (_) {},
              onSaveProgress: (_) {},
              tileBuilder: (context, index, itemKey, screenWidth,
                  estimatedHeight, onResolved, onFailed) {
                itemKeys[index] = itemKey as GlobalKey;
                onResolved(index, heights[index]);
                return SizedBox(
                  key: itemKey,
                  width: screenWidth,
                  height: heights[index],
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final lastBox =
        itemKeys[4]!.currentContext!.findRenderObject() as RenderBox;
    final lastBottom =
        lastBox.localToGlobal(Offset(0, lastBox.size.height)).dy;
    expect(lastBottom, closeTo(600.0, 0.5));
  });

  testWidgets(
      'restoration overlay unlocks without deadlock when target image fails',
      (WidgetTester tester) async {
    final pages = buildPages(5);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 600,
            child: WebtoonViewport(
              pages: pages,
              providerId: 'test',
              initialPosition: const ReadingPosition(
                pageIndex: 2,
                pageOffsetRatio: 0.5,
                anchorEdge: ReadingAnchorEdge.top,
              ),
              onVisibleIndexChanged: (_) {},
              onSaveProgress: (_) {},
              tileBuilder: (context, index, itemKey, screenWidth,
                  estimatedHeight, onResolved, onFailed) {
                if (index == 2) {
                  onFailed(index);
                } else {
                  onResolved(index, 500.0);
                }
                return SizedBox(
                  key: itemKey,
                  width: screenWidth,
                  height: 500.0,
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('tapping empty area below short chapter still triggers toggleUI',
      (WidgetTester tester) async {
    final pages = buildPages(1);
    int tapCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 600,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => tapCount++,
              child: WebtoonViewport(
                pages: pages,
                providerId: 'test',
                initialPosition: ReadingPosition.start(),
                onVisibleIndexChanged: (_) {},
                onSaveProgress: (_) {},
                tileBuilder: (context, index, itemKey, screenWidth,
                    estimatedHeight, onResolved, onFailed) {
                  onResolved(index, 200.0);
                  return SizedBox(
                    key: itemKey,
                    width: screenWidth,
                    height: 200.0,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap in the empty area below the 200px image
    await tester.tapAt(const Offset(200, 500));
    await tester.pump();
    expect(tapCount, 1);
  });
}

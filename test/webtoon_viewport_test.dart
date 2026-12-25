import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/features/comic/domain/models/page.dart';
import 'package:mekuru/features/viewer/domain/models/reading_position.dart';
import 'package:mekuru/features/viewer/domain/services/viewer_image_session.dart';
import 'package:mekuru/features/viewer/presentation/coordinators/viewer_gesture_coordinator.dart';
import 'package:mekuru/features/viewer/presentation/widgets/viewer_gesture_layer.dart';
import 'package:mekuru/features/viewer/presentation/widgets/viewer_image_tile.dart';
import 'package:mekuru/features/viewer/presentation/widgets/webtoon_image_placeholder.dart';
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
    final coordinator = ViewerGestureCoordinator(onToggleUI: () => tapCount++);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 600,
            child: ViewerGestureLayer(
              coordinator: coordinator,
              child: WebtoonViewport(
                pages: pages,
                initialPosition: ReadingPosition.start(),
                onScrollBraked: coordinator.onScrollBraked,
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

  testWidgets(
      'tapping during ballistic fling brakes scroll without toggling UI, then next idle tap toggles UI',
      (WidgetTester tester) async {
    final pages = buildPages(10);
    int toggleCount = 0;
    final coordinator =
        ViewerGestureCoordinator(onToggleUI: () => toggleCount++);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 600,
            child: ViewerGestureLayer(
              coordinator: coordinator,
              child: WebtoonViewport(
                pages: pages,
                initialPosition: ReadingPosition.start(),
                onScrollBraked: coordinator.onScrollBraked,
                onVisibleIndexChanged: (_) {},
                onSaveProgress: (_) {},
                tileBuilder: (context, index, itemKey, screenWidth,
                    estimatedHeight, onResolved, onFailed) {
                  onResolved(index, 500.0);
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
      ),
    );
    await tester.pumpAndSettle();

    // 1. Fling upward to start ballistic scrolling
    await tester.fling(
        find.byType(WebtoonViewport), const Offset(0, -300), 3000);
    // Advance a couple frames so BallisticScrollActivity is actively running
    await tester.pump(const Duration(milliseconds: 32));

    // 2. Tap to brake the ballistic scroll
    await tester.tapAt(const Offset(200, 300));
    await tester.pumpAndSettle();

    // Must NOT toggle UI on the brake tap
    expect(toggleCount, 0);

    // 3. Tap again while idle -> MUST toggle UI
    await tester.tapAt(const Offset(200, 300));
    await tester.pump();
    expect(toggleCount, 1);
  });

  testWidgets(
      'ViewerImageTile renders RawImage synchronously on first frame when pre-primed',
      (WidgetTester tester) async {
    final testImage = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 100, 150),
        Paint()..color = const Color(0xFFFFFFFF),
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(100, 150);
      picture.dispose();
      return image;
    });
    final completer = _ManualImageStreamCompleter()
      ..emitImage(ImageInfo(image: testImage!, scale: 1.0));
    final keepAlive = completer.keepAlive();

    final loader = _FakePageImageLoader(
      onWatch: (_) => completer,
      onRetry: (_) => completer,
      knownAspectRatio: 1.5,
    );

    double? measuredHeight;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 600,
            child: ViewerImageTile(
              index: 0,
              imageLoader: loader,
              screenWidth: 400,
              onImageResolved: (_, h) => measuredHeight = h,
            ),
          ),
        ),
      ),
    );

    // Must render RawImage immediately on the VERY FIRST frame with ZERO placeholder!
    expect(find.byType(RawImage), findsOneWidget);
    expect(find.byType(WebtoonImagePlaceholder), findsNothing);
    expect(measuredHeight, closeTo(600.0, 0.1));

    keepAlive.dispose();
  });

  testWidgets('ViewerImageTile displays retry UI on error and recovers on tap',
      (WidgetTester tester) async {
    final testImage = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 100, 150),
        Paint()..color = const Color(0xFFFFFFFF),
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(100, 150);
      picture.dispose();
      return image;
    });
    final failingCompleter = _ManualImageStreamCompleter();
    final successCompleter = _ManualImageStreamCompleter()
      ..emitImage(ImageInfo(image: testImage!, scale: 1.0));
    final keepAlive = successCompleter.keepAlive();

    int retryCount = 0;
    final loader = _FakePageImageLoader(
      onWatch: (_) => failingCompleter,
      onRetry: (_) {
        retryCount++;
        return successCompleter;
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 600,
            child: ViewerImageTile(
              index: 0,
              imageLoader: loader,
              screenWidth: 400,
            ),
          ),
        ),
      ),
    );

    // Initially loading placeholder is shown
    expect(find.byType(WebtoonImagePlaceholder), findsOneWidget);

    // Emit load error -> retry UI must appear
    failingCompleter.emitError(Exception('Network error'));
    await tester.pump();
    expect(find.text('點擊重新載入'), findsOneWidget);

    // Tap retry -> switches to successCompleter and renders RawImage immediately
    await tester.tap(find.text('點擊重新載入'));
    await tester.pump();

    expect(retryCount, 1);
    expect(find.byType(RawImage), findsOneWidget);

    keepAlive.dispose();
  });
}

class _ManualImageStreamCompleter extends ImageStreamCompleter {
  void emitImage(ImageInfo info) => setImage(info);
  void emitError(Object error) => reportError(
        context: ErrorDescription('test image load error'),
        exception: error,
        silent: true,
      );
}

class _FakePageImageLoader implements ViewerPageImageLoader {
  final ImageStreamCompleter Function(int index) onWatch;
  final ImageStreamCompleter Function(int index) onRetry;
  final double? knownAspectRatio;

  _FakePageImageLoader({
    required this.onWatch,
    required this.onRetry,
    this.knownAspectRatio,
  });

  @override
  ImageStreamCompleter watchPage(int index) => onWatch(index);

  @override
  ImageStreamCompleter retryPage(int index) => onRetry(index);

  @override
  double? getKnownAspectRatio(int index) => knownAspectRatio;
}

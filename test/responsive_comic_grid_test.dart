import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/widgets/comic_grid/comic_grid_footer.dart';
import 'package:mekuru/core/widgets/comic_grid/responsive_comic_grid.dart';
import 'package:mekuru/features/comic/domain/models/comic_card_data.dart';

List<ComicCardData> _generateComics(int count, {String providerId = 'manwa'}) {
  return List.generate(
    count,
    (i) => ComicCardData(
      providerId: providerId,
      comicId: 'c$i',
      title: 'Comic $i',
    ),
  );
}

void main() {
  group('ResponsiveComicGrid Widget Tests', () {
    testWidgets('renders all items and handles removal with proper dynamic keys',
        (tester) async {
      final card1 = const ComicCardData(
        providerId: 'manwa',
        comicId: 'c1',
        title: 'Comic 1',
      );
      final card2 = const ComicCardData(
        providerId: 'manwa',
        comicId: 'c2',
        title: 'Comic 2',
      );
      final card3 = const ComicCardData(
        providerId: 'webtoon',
        comicId: 'c3',
        title: 'Comic 3',
      );

      ComicCardData? tappedCard;
      ComicCardData? longPressedCard;
      var currentList = [card1, card2, card3];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return ResponsiveComicGrid(
                  comics: currentList,
                  onTap: (c) => tappedCard = c,
                  onLongPress: (c) => longPressedCard = c,
                );
              },
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('manwa_c1')), findsOneWidget);
      expect(find.byKey(const ValueKey('manwa_c2')), findsOneWidget);
      expect(find.byKey(const ValueKey('webtoon_c3')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('manwa_c1')));
      expect(tappedCard, equals(card1));

      await tester.longPress(find.byKey(const ValueKey('manwa_c2')));
      expect(longPressedCard, equals(card2));

      currentList = [card1, card3];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ResponsiveComicGrid(
              comics: currentList,
              onTap: (c) => tappedCard = c,
              onLongPress: (c) => longPressedCard = c,
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('manwa_c1')), findsOneWidget);
      expect(find.byKey(const ValueKey('manwa_c2')), findsNothing);
      expect(find.byKey(const ValueKey('webtoon_c3')), findsOneWidget);
    });

    testWidgets(
        'triggers lookahead prefetch proactively well before reaching bottom or footer',
        (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      int prefetchCount = 0;
      final comics = _generateComics(30);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ResponsiveComicGrid(
              controller: scrollController,
              comics: comics,
              canAutoPrefetch: true,
              onPrefetchRequested: () => prefetchCount++,
              footerState: const GridFooterState.none(),
              onTap: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();

      // 30 comics in 2 columns (~3855px) comfortably exceeds viewport (800) + buffer (1200)
      expect(prefetchCount, 0);

      // Jump to 1900px: still >1100px of real comics remaining below viewport (nowhere near bottom!)
      scrollController.jumpTo(1900);
      await tester.pump();

      expect(prefetchCount, 1);
      expect(
        scrollController.position.pixels,
        lessThan(scrollController.position.maxScrollExtent - 1000),
      );
    });

    testWidgets(
        'triggers underflow auto-fill immediately without scrolling when content is short',
        (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      int prefetchCount = 0;
      final comics = _generateComics(4); // Only 2 rows (~514px < 2000px)

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ResponsiveComicGrid(
              comics: comics,
              canAutoPrefetch: true,
              onPrefetchRequested: () => prefetchCount++,
              onTap: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();

      expect(prefetchCount, 1);
    });

    testWidgets('renders interactive error and autoFillPaused footers while keeping cards',
        (tester) async {
      bool retried = false;
      bool continued = false;
      final comics = _generateComics(2);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ResponsiveComicGrid(
              comics: comics,
              footerState: GridFooterState.error(
                message: '網路逾時',
                onRetry: () => retried = true,
              ),
              onTap: (_) {},
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('manwa_c0')), findsOneWidget);
      expect(find.text('網路逾時'), findsOneWidget);
      await tester.tap(find.text('重試'));
      expect(retried, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ResponsiveComicGrid(
              comics: comics,
              footerState: GridFooterState.autoFillPaused(
                scannedPages: 3,
                onContinue: () => continued = true,
              ),
              onTap: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('已連續掃描 3 頁無符合篩選條件的漫畫'), findsOneWidget);
      await tester.tap(find.text('繼續載入更多'));
      expect(continued, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ResponsiveComicGrid(
              comics: comics,
              footerState: const GridFooterState.exhausted(),
              onTap: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('已顯示全部內容'), findsOneWidget);
    });

    testWidgets('adapts crossAxisCount to 4 columns on wide screens',
        (tester) async {
      tester.view.physicalSize = const Size(960, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final comics = _generateComics(8);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ResponsiveComicGrid(
              comics: comics,
              onTap: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();

      final top0 = tester.getTopLeft(find.byKey(const ValueKey('manwa_c0'))).dy;
      final top3 = tester.getTopLeft(find.byKey(const ValueKey('manwa_c3'))).dy;
      final top4 = tester.getTopLeft(find.byKey(const ValueKey('manwa_c4'))).dy;

      // Cards 0..3 are on the same first row; card 4 wraps to the second row
      expect(top3, closeTo(top0, 0.01));
      expect(top4, greaterThan(top0));
    });
  });
}

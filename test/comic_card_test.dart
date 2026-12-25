import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mekuru/core/widgets/comic_card.dart';
import 'package:mekuru/features/comic/domain/models/comic_card_data.dart';

void main() {
  Widget buildCard(ComicCardData data) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 175,
            height: 260,
            child: ComicCard(data: data),
          ),
        ),
      ),
    );
  }

  testWidgets('caps visible tags at 3 without +N badge and ignores blank tags',
      (tester) async {
    await tester.pumpWidget(
      buildCard(
        const ComicCardData(
          providerId: 'local',
          comicId: 'c1',
          title: 'Multi-tag Comic',
          tags: [
            '  ',
            '奇幻',
            '熱血',
            '冒險',
            '戀愛',
            '校園',
            '搞笑',
            '懸疑',
            '科幻',
            '日常',
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('奇幻'), findsOneWidget);
    expect(find.text('熱血'), findsOneWidget);
    expect(find.text('冒險'), findsOneWidget);
    expect(find.text('戀愛'), findsNothing);
    expect(find.text('+6'), findsNothing);
  });

  testWidgets('keeps progressLabel visible alongside capped tags',
      (tester) async {
    await tester.pumpWidget(
      buildCard(
        const ComicCardData(
          providerId: 'copymg',
          comicId: 'c2',
          title: 'Library Comic',
          tags: ['奇幻', '熱血', '冒險', '戀愛'],
          progressLabel: '5/12',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('奇幻'), findsOneWidget);
    expect(find.text('熱血'), findsOneWidget);
    expect(find.text('冒險'), findsOneWidget);
    expect(find.text('戀愛'), findsNothing);
    expect(find.text('5/12'), findsOneWidget);
  });
}

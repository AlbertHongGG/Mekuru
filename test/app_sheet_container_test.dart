import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/widgets/app_bottom_sheet.dart';
import 'package:mekuru/core/widgets/app_confirm_bottom_sheet.dart';
import 'package:mekuru/core/widgets/app_multi_select_bottom_sheet.dart';
import 'package:mekuru/core/widgets/app_sheet_action_tile.dart';
import 'package:mekuru/core/widgets/app_sheet_container.dart';
import 'package:mekuru/core/widgets/app_switch.dart';
import 'package:mekuru/core/widgets/app_toggle_bottom_sheet.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/domain/models/comic_card_data.dart';
import 'package:mekuru/features/comic/presentation/widgets/chapter_list_bottom_sheet.dart';
import 'package:mekuru/features/library/presentation/widgets/comic_quick_action_sheet.dart';

void main() {
  TextStyle findTitleStyle(WidgetTester tester, String title) {
    final textWidget = tester.widget<Text>(find.text(title));
    return textWidget.style!;
  }

  group('BottomSheet Design System Consistency', () {
    testWidgets('AppBottomSheet and AppConfirmBottomSheet share compact style',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppBottomSheet<String>(
              title: '排序方式',
              selectedValue: 'a',
              items: [
                AppBottomSheetItemData(
                  title: '選項 A',
                  leadingIcon: Icons.sort,
                  value: 'a',
                ),
              ],
              onItemSelected: (_) {},
            ),
          ),
        ),
      );

      expect(find.byType(AppSheetContainer), findsOneWidget);
      final compactStyleA = findTitleStyle(tester, '排序方式');
      expect(compactStyleA.fontSize, 13);
      expect(compactStyleA.fontWeight, FontWeight.w700);
      expect(compactStyleA.letterSpacing, 2.0);
      expect(compactStyleA.fontFamily, 'Outfit');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppConfirmBottomSheet(
              title: '徹底刪除漫畫',
              onConfirmed: () {},
            ),
          ),
        ),
      );

      expect(find.byType(AppSheetContainer), findsOneWidget);
      final compactStyleB = findTitleStyle(tester, '徹底刪除漫畫');
      expect(compactStyleB, compactStyleA);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppToggleBottomSheet<String>(
              title: '搜尋來源',
              enabledValues: const {'a'},
              items: [
                AppBottomSheetItemData(
                  title: '選項 A',
                  leadingIcon: Icons.wifi_rounded,
                  value: 'a',
                ),
              ],
              onToggle: (_) {},
            ),
          ),
        ),
      );

      expect(find.byType(AppSheetContainer), findsOneWidget);
      expect(find.byType(AppSwitch), findsOneWidget);
      final compactStyleC = findTitleStyle(tester, '搜尋來源');
      expect(compactStyleC, compactStyleA);
    });

    testWidgets(
        'ChapterListBottomSheet and AppMultiSelectBottomSheet share toolbar style',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 500,
              child: ChapterListBottomSheet(
                providerId: 'test',
                comicId: '1',
                chapters: const [
                  Chapter(id: 'c1', title: '第 1 話', order: 1),
                ],
                lastReadChapterId: null,
                isSortDescending: true,
                onToggleSort: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.byType(AppSheetContainer), findsOneWidget);
      final toolbarStyleA = findTitleStyle(tester, '章節列表');
      expect(toolbarStyleA.fontSize, 15);
      expect(toolbarStyleA.fontWeight, FontWeight.bold);
      expect(toolbarStyleA.letterSpacing, 1.5);
      expect(toolbarStyleA.fontFamily, 'Outfit');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppMultiSelectBottomSheet<String>(
              title: '篩選標籤',
              options: const [
                AppSelectOption(value: '奇幻', label: '奇幻'),
                AppSelectOption(value: '冒險', label: '冒險'),
              ],
              selectedValues: const {'奇幻'},
              isExcludeMode: false,
              onToggle: (_) {},
              onToggleMode: () {},
              onReset: () {},
            ),
          ),
        ),
      );

      expect(find.byType(AppSheetContainer), findsOneWidget);
      final toolbarStyleB = findTitleStyle(tester, '篩選標籤');
      expect(toolbarStyleB, toolbarStyleA);
    });

    testWidgets(
        'ComicQuickActionSheet renders context header and shared action tiles',
        (tester) async {
      bool viewedDetails = false;
      bool removedFavorite = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ComicQuickActionSheet(
              comic: const ComicCardData(
                comicId: '123',
                providerId: 'comicwf',
                title: '測試漫畫標題',
                tags: ['ComicWF', '11/25'],
                progressLabel: '21/145',
              ),
              onViewDetails: () => viewedDetails = true,
              onRemoveFavorite: () => removedFavorite = true,
            ),
          ),
        ),
      );

      expect(find.byType(AppSheetContainer), findsOneWidget);
      expect(find.byType(AppSheetActionTile), findsNWidgets(2));
      expect(find.text('測試漫畫標題'), findsOneWidget);
      expect(find.text('ComicWF · 11/25 · 21/145'), findsOneWidget);

      await tester.tap(find.text('查看詳情'));
      await tester.pump();
      expect(viewedDetails, isTrue);

      await tester.tap(find.text('從書庫移除'));
      await tester.pump();
      expect(removedFavorite, isTrue);
    });
  });
}

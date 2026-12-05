import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/widgets/app_bottom_sheet.dart';
import 'package:mekuru/core/widgets/app_confirm_bottom_sheet.dart';
import 'package:mekuru/core/widgets/app_multi_select_bottom_sheet.dart';
import 'package:mekuru/core/widgets/app_sheet_container.dart';
import 'package:mekuru/features/comic/domain/models/chapter.dart';
import 'package:mekuru/features/comic/presentation/widgets/chapter_list_bottom_sheet.dart';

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
            body: AppMultiSelectBottomSheet(
              title: '篩選標籤',
              items: const {'奇幻', '冒險'},
              selectedItems: const {'奇幻'},
              isExcludeMode: false,
              onToggleItem: (_) {},
              onToggleMode: () {},
              onClearAll: () {},
            ),
          ),
        ),
      );

      expect(find.byType(AppSheetContainer), findsOneWidget);
      final toolbarStyleB = findTitleStyle(tester, '篩選標籤');
      expect(toolbarStyleB, toolbarStyleA);
    });
  });
}

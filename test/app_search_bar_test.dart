import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/widgets/app_search_bar.dart';

void main() {
  group('AppSearchBar Widget Tests', () {
    testWidgets(
        'toggles compact height, reacts to text for clear button, and triggers submit/clear callbacks',
        (tester) async {
      final controller = TextEditingController();
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);

      String? submittedText;
      int clearCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppSearchBar(
              inputKey: const Key('test_input'),
              clearButtonKey: const Key('test_clear'),
              controller: controller,
              focusNode: focusNode,
              compact: false,
              alwaysShowClear: false,
              onSubmitted: (val) => submittedText = val,
              onClear: () {
                clearCount++;
                controller.clear();
              },
            ),
          ),
        ),
      );

      // Non-compact height is 52 and clear button hidden when empty
      final nonCompactSize = tester.getSize(find.byType(AppSearchBar));
      expect(nonCompactSize.height, 52);
      expect(find.byKey(const Key('test_clear')), findsNothing);

      // Entering text reveals clear button automatically via ValueListenableBuilder
      await tester.enterText(find.byKey(const Key('test_input')), '進擊');
      await tester.pump();
      expect(find.byKey(const Key('test_clear')), findsOneWidget);

      await tester.testTextInput.receiveAction(TextInputAction.search);
      expect(submittedText, '進擊');

      await tester.tap(find.byKey(const Key('test_clear')));
      await tester.pump();
      expect(clearCount, 1);
      expect(controller.text, isEmpty);
      expect(find.byKey(const Key('test_clear')), findsNothing);
    });

    testWidgets('alwaysShowClear keeps clear button visible when text is empty in compact mode',
        (tester) async {
      final controller = TextEditingController();
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppSearchBar(
              clearButtonKey: const Key('test_clear'),
              controller: controller,
              focusNode: focusNode,
              compact: true,
              alwaysShowClear: true,
              onSubmitted: (_) {},
              onClear: () {},
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(AppSearchBar)).height, 44);
      expect(find.byKey(const Key('test_clear')), findsOneWidget);
    });
  });
}

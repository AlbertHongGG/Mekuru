import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/widgets/search_dialog.dart';

void main() {
  group('SearchDialog Widget Tests', () {
    testWidgets(
        'clear button only clears input without closing dialog or triggering onSearch',
        (tester) async {
      final submitted = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (_) => SearchDialog(
                      initialQuery: '舊關鍵字',
                      onSearch: submitted.add,
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('舊關鍵字'), findsOneWidget);

      // Tapping X only clears the TextField; dialog stays open & onSearch is NOT called
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      expect(find.byType(SearchDialog), findsOneWidget);
      expect(find.text('舊關鍵字'), findsNothing);
      expect(submitted, isEmpty);

      // Entering text with surrounding whitespace and submitting trims & closes dialog
      await tester.enterText(find.byType(TextField), '  進擊的巨人  ');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.byType(SearchDialog), findsNothing);
      expect(submitted, ['進擊的巨人']);
    });
  });
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mekuru/core/widgets/searchable_app_bar.dart';

class _TestHost extends StatefulWidget {
  final ValueChanged<String> onSubmitted;

  const _TestHost({required this.onSubmitted});

  @override
  State<_TestHost> createState() => _TestHostState();
}

class _TestHostState extends State<_TestHost> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  bool _isExpanded = false;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SearchableAppBar(
        title: const Text('書庫'),
        isExpanded: _isExpanded,
        controller: _controller,
        focusNode: _focusNode,
        hintText: '搜尋書庫...',
        searchOpenKey: const Key('search_open'),
        inputKey: const Key('search_input'),
        clearButtonKey: const Key('search_clear'),
        onOpen: () => setState(() => _isExpanded = true),
        onClose: () {
          _controller.clear();
          setState(() => _isExpanded = false);
        },
        onSubmitted: widget.onSubmitted,
        actions: [
          IconButton(
            key: const Key('action_filter'),
            icon: const Icon(Icons.filter_list_rounded),
            onPressed: () {},
          ),
          IconButton(
            key: const Key('action_sort'),
            icon: const Icon(Icons.sort_rounded),
            onPressed: () {},
          ),
        ],
      ),
      body: const SizedBox.shrink(),
    );
  }
}

void main() {
  group('SearchableAppBar Widget Tests', () {
    testWidgets(
        'places search icon leftmost of actions, keeps action dx pinned during expansion, and supports full lifecycle',
        (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? lastQuery;

      await tester.pumpWidget(
        MaterialApp(
          home: _TestHost(onSubmitted: (q) => lastQuery = q),
        ),
      );

      final searchDxBefore =
          tester.getTopLeft(find.byKey(const Key('search_open'))).dx;
      final filterDxBefore =
          tester.getTopLeft(find.byKey(const Key('action_filter'))).dx;
      final sortDxBefore =
          tester.getTopLeft(find.byKey(const Key('action_sort'))).dx;

      // Search icon is strictly to the left of filter and sort actions
      expect(searchDxBefore, lessThan(filterDxBefore));
      expect(filterDxBefore, lessThan(sortDxBefore));

      // Expand search bar
      await tester.tap(find.byKey(const Key('search_open')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 130)); // Mid-animation

      // Mid-animation: action icons MUST NOT move horizontally at all
      expect(
        tester.getTopLeft(find.byKey(const Key('action_filter'))).dx,
        filterDxBefore,
      );
      expect(
        tester.getTopLeft(find.byKey(const Key('action_sort'))).dx,
        sortDxBefore,
      );
      // Search icon has moved leftward toward the start edge
      expect(
        tester.getTopLeft(find.byKey(const Key('search_open'))).dx,
        lessThan(searchDxBefore),
      );

      await tester.pumpAndSettle();

      // Fully expanded: action icons still strictly pinned
      expect(
        tester.getTopLeft(find.byKey(const Key('action_filter'))).dx,
        filterDxBefore,
      );
      expect(
        tester.getTopLeft(find.byKey(const Key('action_sort'))).dx,
        sortDxBefore,
      );

      // Submit query and edit in place
      await tester.enterText(find.byKey(const Key('search_input')), '海賊王');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(lastQuery, '海賊王');

      await tester.enterText(find.byKey(const Key('search_input')), '火影');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(lastQuery, '火影');

      // Tap close (✕) collapses back to initial position
      await tester.tap(find.byKey(const Key('search_clear')));
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.byKey(const Key('search_open'))).dx,
        closeTo(searchDxBefore, 0.1),
      );
      expect(find.byKey(const Key('search_input')), findsNothing);
    });
  });
}

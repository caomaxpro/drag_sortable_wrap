import 'package:drag_sortable_wrap/drag_sortable_wrap.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const initial = ['a', 'b', 'c', 'd'];
Finder tile(String id) => find.byKey(ValueKey('item-$id'));

Widget board({
  List<String> items = initial,
  required ValueChanged<List<String>> onReorder,
  double width = 400,
  bool enabled = true,
  bool handles = false,
  TextDirection direction = TextDirection.ltr,
  Widget Function(BuildContext, String)? placeholder,
  Widget Function(BuildContext, String)? feedback,
}) => MaterialApp(
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: Directionality(
        textDirection: direction,
        child: SizedBox(
          width: width,
          child: DragSortableWrap<String>(
            items: items,
            itemId: (item) => item,
            enabled: enabled,
            useDragHandles: handles,
            animationDuration: Duration.zero,
            placeholderBuilder: placeholder,
            feedbackBuilder: feedback,
            onReorder: onReorder,
            itemBuilder: (context, item, state) => Container(
              key: state == SortableItemState.idle
                  ? ValueKey('item-$item')
                  : null,
              width: 80,
              height: item == 'b' ? 60 : 48,
              color: Colors.blue,
              child: handles
                  ? Center(
                      child: DragSortableHandle(
                        child: Icon(
                          Icons.drag_handle,
                          key: ValueKey('handle-$item'),
                        ),
                      ),
                    )
                  : Text(item),
            ),
          ),
        ),
      ),
    ),
  ),
);

Future<void> dragTo(WidgetTester tester, Finder from, Offset target) async {
  final gesture = await tester.startGesture(tester.getCenter(from));
  await gesture.moveBy(const Offset(25, 2));
  await tester.pump();
  await gesture.moveTo(target);
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('diagonal drag sorts arbitrary widgets', (tester) async {
    var order = initial;
    await tester.pumpWidget(board(onReorder: (value) => order = value));
    await dragTo(
      tester,
      tile('a'),
      tester.getCenter(tile('c')) + const Offset(50, 5),
    );
    expect(order, ['b', 'c', 'a', 'd']);
    expect(() => order.add('x'), throwsUnsupportedError);
  });

  testWidgets('wrap reflows and supports cross-row dragging', (tester) async {
    var order = initial;
    await tester.pumpWidget(
      board(width: 180, onReorder: (value) => order = value),
    );
    expect(
      tester.getTopLeft(tile('c')).dy,
      greaterThan(tester.getTopLeft(tile('a')).dy),
    );
    await dragTo(
      tester,
      tile('a'),
      tester.getCenter(tile('d')) + const Offset(35, 0),
    );
    expect(order.first, isNot('a'));
    await tester.pumpWidget(board(width: 500, items: order, onReorder: (_) {}));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(tile('d')).dy, tester.getTopLeft(tile('a')).dy);
  });

  testWidgets('parent echo keeps drag active', (tester) async {
    var order = List<String>.of(initial);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, update) => DragSortableWrap<String>(
              items: order,
              itemId: (item) => item,
              animationDuration: Duration.zero,
              onReorder: (value) => update(() => order = value),
              itemBuilder: (_, item, state) => SizedBox(
                key: state == SortableItemState.idle
                    ? ValueKey('item-$item')
                    : null,
                width: 80,
                height: 48,
                child: Text(item),
              ),
            ),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(tester.getCenter(tile('a')));
    await gesture.moveBy(const Offset(25, 0));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(tile('c')) + const Offset(45, 0));
    await tester.pump();
    expect(order, ['b', 'c', 'a', 'd']);
    expect(find.text('a'), findsNWidgets(2));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('a'), findsOneWidget);
  });

  testWidgets('disabled items do not start drag', (tester) async {
    var calls = 0;
    await tester.pumpWidget(board(enabled: false, onReorder: (_) => calls++));
    await tester.drag(tile('a'), const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(calls, 0);
  });

  testWidgets('handle restricts dragging to handle widget', (tester) async {
    var order = initial;
    await tester.pumpWidget(
      board(handles: true, onReorder: (value) => order = value),
    );
    final outside = await tester.startGesture(
      tester.getTopLeft(tile('a')) + const Offset(2, 2),
    );
    await outside.moveBy(const Offset(200, 0));
    await outside.up();
    await tester.pumpAndSettle();
    expect(order, initial);
    await dragTo(
      tester,
      find.byKey(const ValueKey('handle-a')),
      tester.getCenter(tile('c')) + const Offset(45, 0),
    );
    expect(order, ['b', 'c', 'a', 'd']);
  });

  testWidgets('custom feedback and placeholder are shown during drag', (
    tester,
  ) async {
    await tester.pumpWidget(
      board(
        onReorder: (_) {},
        feedback: (_, item) => const Text('feedback'),
        placeholder: (_, item) => const Text('placeholder'),
      ),
    );
    final gesture = await tester.startGesture(tester.getCenter(tile('a')));
    await gesture.moveBy(const Offset(25, 0));
    await tester.pump();
    expect(find.text('feedback'), findsOneWidget);
    expect(find.text('placeholder'), findsOneWidget);
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(find.text('feedback'), findsNothing);
  });

  testWidgets('RTL drag reorders in reading order', (tester) async {
    var order = initial;
    await tester.pumpWidget(
      board(direction: TextDirection.rtl, onReorder: (value) => order = value),
    );
    expect(
      tester.getCenter(tile('a')).dx,
      greaterThan(tester.getCenter(tile('b')).dx),
    );
    final gesture = await tester.startGesture(tester.getCenter(tile('a')));
    await gesture.moveBy(const Offset(-25, 0));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(tile('c')) - const Offset(45, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(order, ['b', 'c', 'a', 'd']);
  });

  testWidgets('keyboard moves focused item', (tester) async {
    var order = initial;
    await tester.pumpWidget(board(onReorder: (value) => order = value));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(order, ['b', 'a', 'c', 'd']);
  });

  testWidgets('screen reader move action reorders an item', (tester) async {
    final semantics = tester.ensureSemantics();
    var order = initial;
    await tester.pumpWidget(board(onReorder: (value) => order = value));
    final node = tester.getSemantics(
      find
          .byWidgetPredicate(
            (widget) =>
                widget is Semantics &&
                widget.properties.customSemanticsActions != null,
          )
          .first,
    );
    final action = CustomSemanticsAction.getIdentifier(
      const CustomSemanticsAction(label: 'Move later'),
    );
    tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
      node.id,
      SemanticsAction.customAction,
      action,
    );
    await tester.pumpAndSettle();
    expect(order, ['b', 'a', 'c', 'd']);
    semantics.dispose();
  });

  testWidgets('duplicate IDs fail fast', (tester) async {
    await tester.pumpWidget(board(items: const ['a', 'a'], onReorder: (_) {}));
    expect(tester.takeException(), isA<ArgumentError>());
  });

  testWidgets('real child size changes reflow without a cache key', (
    tester,
  ) async {
    var wide = false;
    late void Function(void Function()) update;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 180,
              child: StatefulBuilder(
                builder: (context, setState) {
                  update = setState;
                  return DragSortableWrap<String>(
                    items: initial,
                    itemId: (item) => item,
                    onReorder: (_) {},
                    itemBuilder: (context, item, state) => SizedBox(
                      key: ValueKey(item),
                      width: item == 'a' && wide ? 150 : 70,
                      height: 40,
                      child: item == 'a' ? const Icon(Icons.photo) : Text(item),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    final before = tester.getTopLeft(find.byKey(const ValueKey('b'))).dy;
    update(() => wide = true);
    await tester.pump();
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('b'))).dy,
      greaterThan(before),
    );
  });

  testWidgets('different items may have the same visible text', (tester) async {
    var order = [1, 2, 3];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DragSortableWrap<int>(
            items: order,
            itemId: (item) => item,
            onReorder: (value) => order = value,
            animationDuration: Duration.zero,
            itemBuilder: (_, item, state) => SizedBox(
              key: state == SortableItemState.idle ? ValueKey(item) : null,
              width: 70,
              height: 48,
              child: const Text('same'),
            ),
          ),
        ),
      ),
    );
    await dragTo(
      tester,
      find.byKey(const ValueKey(1)),
      tester.getCenter(find.byKey(const ValueKey(3))) + const Offset(40, 0),
    );
    expect(order, [2, 3, 1]);
  });
}

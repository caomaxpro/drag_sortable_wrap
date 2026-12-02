import 'package:drag_sortable_wrap/drag_sortable_wrap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('stationary-order drag does not rebuild item content', (
    tester,
  ) async {
    var builds = 0;
    var feedbackBuilds = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            child: DragSortableWrap<int>(
              items: List.generate(100, (index) => index),
              itemId: (item) => item,
              onReorder: (_) {},
              itemBuilder: (context, item, state) {
                if (state == SortableItemState.idle) {
                  builds++;
                } else {
                  feedbackBuilds++;
                }
                return SizedBox(
                  key: item == 0 && state == SortableItemState.idle
                      ? const ValueKey('first')
                      : state == SortableItemState.dragging
                      ? const ValueKey('feedback')
                      : null,
                  width: 100,
                  height: 40,
                  child: Text('$item'),
                );
              },
            ),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('first'))),
    );
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump();
    builds = 0;
    feedbackBuilds = 0;
    final startPosition = tester.getTopLeft(
      find.byKey(const ValueKey('feedback')),
    );
    for (var i = 0; i < 5; i++) {
      await gesture.moveBy(const Offset(1, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      builds,
      0,
      reason: 'Moving feedback without a reorder must not rebuild items.',
    );
    expect(feedbackBuilds, 0);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('feedback'))) - startPosition,
      const Offset(5, 0),
    );
    await gesture.cancel();
    await tester.pumpAndSettle();
  });

  testWidgets('reversing a reorder mid-animation keeps tiles continuous', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 500,
              child: DragSortableWrap<int>(
                items: const [0, 1, 2, 3],
                itemId: (item) => item,
                onReorder: (_) {},
                animationDuration: const Duration(milliseconds: 300),
                itemBuilder: (_, item, state) => SizedBox(
                  key: state == SortableItemState.idle
                      ? ValueKey('tile-$item')
                      : null,
                  width: 80,
                  height: 50,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final a = find.byKey(const ValueKey('tile-0'));
    final b = find.byKey(const ValueKey('tile-1'));
    final start = tester.getCenter(a);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(25, 0));
    await tester.pump();
    await gesture.moveTo(start + const Offset(220, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    final before = tester.getTopLeft(b);
    await gesture.moveTo(start - const Offset(10, 0));
    await tester.pump();
    final after = tester.getTopLeft(b);
    expect((after - before).distance, lessThan(1));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('geometry cache is refreshed when an item resizes during drag', (
    tester,
  ) async {
    var wide = false;
    late StateSetter update;
    var changes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 500,
              child: StatefulBuilder(
                builder: (context, setState) {
                  update = setState;
                  return DragSortableWrap<int>(
                    items: const [0, 1, 2],
                    itemId: (item) => item,
                    onReorder: (_) => changes++,
                    itemBuilder: (_, item, state) => SizedBox(
                      key: state == SortableItemState.idle
                          ? ValueKey('item-$item')
                          : null,
                      width: item == 1 && wide ? 180 : 80,
                      height: 50,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('item-0'))),
    );
    await gesture.moveBy(const Offset(25, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(1, 0));
    await tester.pump();
    update(() => wide = true);
    await tester.pump();
    await gesture.moveTo(const Offset(170, 25));
    await tester.pump();
    expect(changes, 0);
    await gesture.up();
    await tester.pumpAndSettle();
  });
}

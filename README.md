# drag_sortable_wrap

A Flutter widget for dragging arbitrary items into order in a horizontal wrapping layout. Items can contain text, icons, images, cards, or any other Flutter widget. Inspired by the word-sorting prototype in [`flutter_word_reorder`](https://github.com/caomaxpro/flutter_word_reorder).

## Install

```yaml
dependencies:
  drag_sortable_wrap:
    git:
      url: https://github.com/caomaxpro/drag_sortable_wrap.git
      ref: v0.1.0
```

## Usage

```dart
import 'package:drag_sortable_wrap/drag_sortable_wrap.dart';

// Inside a State object:
List<MyItem> items = ...;

// Inside build(), under a bounded width:
DragSortableWrap<MyItem>(
  items: items,
  itemId: (item) => item.id,
  onReorder: (newOrder) => setState(() => items = newOrder),
  itemBuilder: (context, item, state) => Card(
    elevation: state == SortableItemState.dragging ? 8 : 0,
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(item.icon),
      Text(item.label),
    ]),
  ),
)
```

Give every item a **stable, unique ID**, even when multiple items look identical. `onReorder` is called with an immutable list whenever the order changes, including during a drag; normally the parent should store and pass it back. The widget also accepts externally replaced lists. A drag cancellation retains changes already reported. Disabling the widget or replacing its list with a different order ends the current drag.

The board needs a bounded width. Its children are laid out by Flutter's `Wrap`, so each can have its own width and height; no separate size cache or manual item-size parameter is needed. Network images should still have explicit dimensions or constraints to avoid changing layout while loading.

## Customize

- `spacing`, `runSpacing`, `padding`, `animationDuration`, `enabled`.
- `feedbackBuilder`: custom visual following the pointer.
- `placeholderBuilder`: visual in the dragged item's slot; its size is constrained to that slot.
- `onDragStart` / `onDragEnd`: observe drag lifecycle. If an external list replacement or disabling interrupts a drag, `onDragEnd` is not called.
- `useDragHandles: true`: place `DragSortableHandle(child: ...)` inside each item to restrict dragging to that child. The default allows dragging the entire item.

By default `itemBuilder` is also called to build the drag feedback with `SortableItemState.dragging`. It must produce a separate widget tree: do not reuse the same `GlobalKey` for both states. Use `feedbackBuilder` for a separate lightweight representation if necessary.

The layout follows the surrounding `Directionality`, including RTL. Focus an item and use arrow keys to move it; screen readers can use the “Move earlier” and “Move later” actions. Those action labels are currently in English.

The widget handles one horizontal sequence wrapping onto multiple rows. It does not automatically scroll a surrounding scrollable, and pan gestures may compete with scrolling; use drag handles when needed. It is not a free-form 2D grid. Item layout changes can move the wrap during a drag, so constrain asynchronously sized content.

The wrap lays out every item; it is not a virtualized list. Drag feedback moves independently of the item tree, and hit-test geometry is reused until layout changes. For expensive items, provide a lightweight `feedbackBuilder` and give images a suitable decoded size.

## Examples and development

The `example/` app includes word sorting, RTL chips, icon cards with handles, and image thumbnails. From `example/`, run `flutter pub get` and `flutter run`; Android and web scaffolding is included.

```sh
flutter pub get
dart format .
flutter analyze
flutter test
```

To run the synthetic frame-timing benchmark on an unlocked device, from `example/`:

```sh
flutter drive --profile -d <device-id> \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/drag_performance_test.dart
```

It logs UI and raster frame timings for 20, 100 and 300 items. Compare runs on the same device and configuration; these synthetic numbers do not guarantee smoothness for every item builder or application.

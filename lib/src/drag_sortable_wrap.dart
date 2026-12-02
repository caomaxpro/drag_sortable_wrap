import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

/// The visual role of an item being built.
enum SortableItemState { idle, dragging }

/// Builds an item or the feedback shown while it is being dragged.
typedef SortableItemBuilder<T> =
    Widget Function(BuildContext context, T item, SortableItemState state);

/// A horizontal wrap whose children can be reordered by dragging.
///
/// Every item must have a unique, stable [itemId]. [onReorder] is called with
/// an immutable snapshot each time the order changes. The parent may echo that
/// order back or replace the items. Give images appropriate size constraints.
///
/// Children are laid out once by Flutter's [Wrap], so their natural sizes,
/// including changes after an image loads, are reflected without a size cache.
class DragSortableWrap<T> extends StatefulWidget {
  const DragSortableWrap({
    super.key,
    required this.items,
    required this.itemId,
    required this.itemBuilder,
    required this.onReorder,
    this.feedbackBuilder,
    this.placeholderBuilder,
    this.onDragStart,
    this.onDragEnd,
    this.enabled = true,
    this.useDragHandles = false,
    this.spacing = 8,
    this.runSpacing = 8,
    this.padding = EdgeInsets.zero,
    this.animationDuration = const Duration(milliseconds: 180),
  }) : assert(spacing >= 0),
       assert(runSpacing >= 0);

  final List<T> items;
  final Object Function(T item) itemId;
  final SortableItemBuilder<T> itemBuilder;
  final ValueChanged<List<T>> onReorder;
  final Widget Function(BuildContext context, T item)? feedbackBuilder;
  final Widget Function(BuildContext context, T item)? placeholderBuilder;
  final ValueChanged<T>? onDragStart;
  final ValueChanged<T>? onDragEnd;
  final bool enabled;

  /// When true, only a [DragSortableHandle] inside an item starts a drag.
  final bool useDragHandles;
  final double spacing;
  final double runSpacing;
  final EdgeInsetsGeometry padding;
  final Duration animationDuration;

  @override
  State<DragSortableWrap<T>> createState() => _DragSortableWrapState<T>();
}

class _DragSortableWrapState<T> extends State<DragSortableWrap<T>> {
  final _boardKey = GlobalKey();
  final _tileKeys = <Object, GlobalKey<_AnimatedTileState>>{};
  late List<T> _items;
  late List<Object> _inputIds;
  Object? _dragId;
  final _dragPosition = ValueNotifier<Offset>(Offset.zero);
  Offset _grabOffset = Offset.zero;
  Size _dragSize = Size.zero;
  bool _geometryDirty = true;
  List<_GeometryRow>? _geometryRows;
  Map<Object, Offset>? _pendingAnimations;
  Offset _paddingOffset = Offset.zero;

  List<Object> _ids(List<T> items) => items.map(widget.itemId).toList();

  bool _same(List<Object> a, List<Object> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _validate(List<Object> ids) {
    if (ids.toSet().length != ids.length) {
      throw ArgumentError('DragSortableWrap requires unique item IDs.');
    }
  }

  @override
  void initState() {
    super.initState();
    _items = List.of(widget.items);
    _inputIds = _ids(_items);
    _validate(_inputIds);
  }

  @override
  void didUpdateWidget(covariant DragSortableWrap<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final incoming = _ids(widget.items);
    _validate(incoming);
    final current = _ids(_items);
    _geometryDirty = true;
    if (!_same(incoming, _inputIds) ||
        (!identical(oldWidget.items, widget.items) &&
            !_same(incoming, current))) {
      if (!_same(incoming, current)) {
        _items = List.of(widget.items);
        _dragId = null;
      } else {
        _items = List.of(widget.items);
      }
      _inputIds = incoming;
    } else {
      final byId = {for (final item in widget.items) widget.itemId(item): item};
      _items = [for (final item in _items) byId[widget.itemId(item)] as T];
    }
    if (!widget.enabled) _dragId = null;
    final active = incoming.toSet();
    _tileKeys.removeWhere((id, _) => !active.contains(id));
  }

  @override
  void dispose() {
    _dragPosition.dispose();
    super.dispose();
  }

  void _markGeometryDirty() {
    _geometryDirty = true;
    final oldPositions = _pendingAnimations;
    _pendingAnimations = null;
    if (oldPositions == null) return;
    for (final entry in oldPositions.entries) {
      if (entry.key == _dragId) continue;
      final renderObject = _tileKeys[entry.key]?.currentContext
          ?.findRenderObject();
      final parentData = renderObject?.parentData;
      if (parentData is WrapParentData) {
        _tileKeys[entry.key]?.currentState?.animateFrom(
          entry.value - (_paddingOffset + parentData.offset),
        );
      }
    }
  }

  RenderBox? get _board {
    final object = _boardKey.currentContext?.findRenderObject();
    return object is RenderBox && object.hasSize ? object : null;
  }

  Rect? _rect(Object id) {
    final board = _board;
    final object = _tileKeys[id]?.currentContext?.findRenderObject();
    if (board == null || object is! RenderBox || !object.hasSize) return null;
    final offset = board.globalToLocal(object.localToGlobal(Offset.zero));
    return offset & object.size;
  }

  void _start(Object id, DragStartDetails details) {
    if (!widget.enabled || _dragId != null) return;
    final rect = _rect(id);
    final board = _board;
    if (rect == null || board == null) return;
    final position = board.globalToLocal(details.globalPosition);
    final item = _items.firstWhere((item) => widget.itemId(item) == id);
    _dragPosition.value = rect.topLeft;
    _geometryDirty = true;
    setState(() {
      _dragId = id;
      _dragSize = rect.size;
      _grabOffset = position - rect.topLeft;
    });
    widget.onDragStart?.call(item);
  }

  void _update(Object id, DragUpdateDetails details) {
    final board = _board;
    if (_dragId != id || board == null) return;
    final pointer = board.globalToLocal(details.globalPosition);
    final position = pointer - _grabOffset;
    final center = position + Offset(_dragSize.width / 2, _dragSize.height / 2);
    final oldIndex = _items.indexWhere((item) => widget.itemId(item) == id);
    if (oldIndex < 0) return;
    final index = _insertionIndex(center, oldIndex);
    final oldRects = index != oldIndex ? _captureRects() : null;
    _dragPosition.value = position;
    if (index != oldIndex) {
      _geometryDirty = true;
      setState(() {
        final moved = _items.removeAt(oldIndex);
        _items.insert(index, moved);
      });
      _animateFrom(oldRects!);
      widget.onReorder(List.unmodifiable(_items));
    }
  }

  List<_GeometryRow>? _buildGeometry() {
    final rows = <_GeometryRow>[];
    var index = 0;
    for (final item in _items) {
      final id = widget.itemId(item);
      if (id == _dragId) continue;
      final rect = _rect(id);
      if (rect == null) return null;
      if (rows.isEmpty || (rows.last.top - rect.top).abs() > 1) {
        rows.add(_GeometryRow(rect.top, rect.bottom, index));
      }
      final row = rows.last;
      if (rect.bottom > row.bottom) row.bottom = rect.bottom;
      row.midpoints.add(rect.center.dx);
      index++;
    }
    _geometryDirty = false;
    return _geometryRows = rows;
  }

  int _insertionIndex(Offset center, int oldIndex) {
    final rows = _geometryDirty ? _buildGeometry() : _geometryRows;
    if (rows == null) return oldIndex;
    if (rows.isEmpty) return 0;
    var closest = rows.first;
    var distance = double.infinity;
    for (final row in rows) {
      final d = (center.dy - (row.top + row.bottom) / 2).abs();
      if (d < distance) {
        distance = d;
        closest = row;
      }
    }
    var index = closest.startIndex;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    for (final midpoint in closest.midpoints) {
      if (rtl ? center.dx > midpoint : center.dx < midpoint) return index;
      index++;
    }
    return index;
  }

  Map<Object, Offset> _captureRects() => {
    for (final item in _items)
      if (_rect(widget.itemId(item)) case final rect?)
        widget.itemId(item):
            rect.topLeft +
            (_tileKeys[widget.itemId(item)]?.currentState?.visualOffset ??
                Offset.zero),
  };

  void _animateFrom(Map<Object, Offset> oldPositions) {
    _pendingAnimations = oldPositions;
  }

  void _end() {
    final id = _dragId;
    if (id == null) return;
    final item = _items.firstWhere((item) => widget.itemId(item) == id);
    setState(() {
      _dragId = null;
      _geometryDirty = true;
    });
    widget.onDragEnd?.call(item);
  }

  void _move(Object id, int delta) {
    if (!widget.enabled || _dragId != null) return;
    final index = _items.indexWhere((item) => widget.itemId(item) == id);
    final target = index + delta;
    if (index < 0 || target < 0 || target >= _items.length) return;
    final old = _captureRects();
    setState(() => _items.insert(target, _items.removeAt(index)));
    _animateFrom(old);
    widget.onReorder(List.unmodifiable(_items));
  }

  Widget _gesture(Object id, Widget child) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onPanStart: widget.enabled ? (details) => _start(id, details) : null,
    onPanUpdate: widget.enabled ? (details) => _update(id, details) : null,
    onPanEnd: widget.enabled ? (_) => _end() : null,
    onPanCancel: widget.enabled ? _end : null,
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    _paddingOffset = widget.padding.resolve(Directionality.of(context)).topLeft;
    return LayoutBuilder(
      builder: (context, constraints) {
        assert(
          constraints.hasBoundedWidth,
          'DragSortableWrap needs bounded width.',
        );
        final dragging = _dragId;
        return SizedBox(
          key: _boardKey,
          width: constraints.maxWidth,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: widget.padding,
                child: _LayoutObserver(
                  onLayout: _markGeometryDirty,
                  child: Wrap(
                    spacing: widget.spacing,
                    runSpacing: widget.runSpacing,
                    children: [
                      for (final item in _items) _buildItem(item, rtl),
                    ],
                  ),
                ),
              ),
              if (dragging != null)
                Positioned(
                  left: 0,
                  top: 0,
                  width: _dragSize.width,
                  height: _dragSize.height,
                  child: ValueListenableBuilder<Offset>(
                    valueListenable: _dragPosition,
                    builder: (context, position, child) =>
                        Transform.translate(offset: position, child: child),
                    child: IgnorePointer(
                      child: ExcludeSemantics(
                        child: _HandleScope(
                          wrap: (child) => child,
                          child: Builder(
                            builder: (context) {
                              final item = _items.firstWhere(
                                (item) => widget.itemId(item) == dragging,
                              );
                              return widget.feedbackBuilder?.call(
                                    context,
                                    item,
                                  ) ??
                                  widget.itemBuilder(
                                    context,
                                    item,
                                    SortableItemState.dragging,
                                  );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildItem(T item, bool rtl) {
    final id = widget.itemId(item);
    final key = _tileKeys.putIfAbsent(
      id,
      () => GlobalKey<_AnimatedTileState>(),
    );
    Widget child = Builder(
      builder: (context) =>
          widget.itemBuilder(context, item, SortableItemState.idle),
    );
    final isDragging = _dragId == id;
    child = Stack(
      children: [
        Opacity(
          opacity: isDragging
              ? (widget.placeholderBuilder == null ? 0.25 : 0)
              : 1,
          child: child,
        ),
        if (isDragging && widget.placeholderBuilder != null)
          Positioned.fill(
            child: IgnorePointer(
              child: widget.placeholderBuilder!(context, item),
            ),
          ),
      ],
    );
    child = _HandleScope(wrap: (child) => _gesture(id, child), child: child);
    if (!widget.useDragHandles) child = _gesture(id, child);
    return _AnimatedTile(
      key: key,
      duration: widget.animationDuration,
      child: FocusableActionDetector(
        enabled: widget.enabled,
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.arrowLeft): _MoveIntent(-1),
          SingleActivator(LogicalKeyboardKey.arrowRight): _MoveIntent(1),
          SingleActivator(LogicalKeyboardKey.arrowUp): _MoveIntent(
            -1,
            horizontal: false,
          ),
          SingleActivator(LogicalKeyboardKey.arrowDown): _MoveIntent(
            1,
            horizontal: false,
          ),
        },
        actions: {
          _MoveIntent: CallbackAction<_MoveIntent>(
            onInvoke: (intent) {
              _move(
                id,
                rtl && intent.horizontal ? -intent.delta : intent.delta,
              );
              return null;
            },
          ),
        },
        child: Semantics(
          customSemanticsActions: widget.enabled
              ? {
                  const CustomSemanticsAction(label: 'Move earlier'): () =>
                      _move(id, -1),
                  const CustomSemanticsAction(label: 'Move later'): () =>
                      _move(id, 1),
                }
              : null,
          child: child,
        ),
      ),
    );
  }
}

class _MoveIntent extends Intent {
  const _MoveIntent(this.delta, {this.horizontal = true});
  final int delta;
  final bool horizontal;
}

class _GeometryRow {
  _GeometryRow(this.top, this.bottom, this.startIndex);

  final double top;
  double bottom;
  final int startIndex;
  final midpoints = <double>[];
}

class _LayoutObserver extends SingleChildRenderObjectWidget {
  const _LayoutObserver({required this.onLayout, required super.child});
  final VoidCallback onLayout;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLayoutObserver(onLayout);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLayoutObserver renderObject,
  ) {
    renderObject.onLayout = onLayout;
  }
}

class _RenderLayoutObserver extends RenderProxyBox {
  _RenderLayoutObserver(this.onLayout);
  VoidCallback onLayout;

  @override
  void performLayout() {
    super.performLayout();
    onLayout();
  }
}

/// Wrap an item subwidget with this handle when [DragSortableWrap.useDragHandles]
/// is true. Taps on other item content will not start a drag.
class DragSortableHandle extends StatelessWidget {
  const DragSortableHandle({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_HandleScope>();
    assert(
      scope != null,
      'DragSortableHandle must be inside DragSortableWrap.',
    );
    return scope?.wrap(child) ?? child;
  }
}

class _HandleScope extends InheritedWidget {
  const _HandleScope({required this.wrap, required super.child});
  final Widget Function(Widget child) wrap;

  @override
  bool updateShouldNotify(_HandleScope oldWidget) => true;
}

class _AnimatedTile extends StatefulWidget {
  const _AnimatedTile({super.key, required this.child, required this.duration});
  final Widget child;
  final Duration duration;

  @override
  State<_AnimatedTile> createState() => _AnimatedTileState();
}

class _AnimatedTileState extends State<_AnimatedTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  Offset _offset = Offset.zero;

  Offset get visualOffset =>
      _offset * (1 - Curves.easeOut.transform(_controller.value));

  void animateFrom(Offset offset) {
    if (offset == Offset.zero) {
      if (_controller.isAnimating) {
        _offset = Offset.zero;
        _controller.value = 1;
      }
      return;
    }
    _offset = offset;
    _controller.duration = widget.duration;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _AnimatedTranslation(
    animation: _controller,
    offset: () => visualOffset,
    child: widget.child,
  );
}

// Update paint directly on animation ticks without rebuilding item subtrees.
class _AnimatedTranslation extends SingleChildRenderObjectWidget {
  const _AnimatedTranslation({
    required this.animation,
    required this.offset,
    required super.child,
  });

  final Animation<double> animation;
  final Offset Function() offset;

  @override
  _RenderAnimatedTranslation createRenderObject(BuildContext context) =>
      _RenderAnimatedTranslation(animation, offset);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderAnimatedTranslation renderObject,
  ) {
    renderObject.offset = offset;
  }
}

class _RenderAnimatedTranslation extends RenderProxyBox {
  _RenderAnimatedTranslation(this.animation, this.offset);

  final Animation<double> animation;
  Offset Function() offset;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    animation.addListener(_onTick);
  }

  @override
  void detach() {
    animation.removeListener(_onTick);
    super.detach();
  }

  void _onTick() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void paint(PaintingContext context, Offset position) {
    if (child == null) return;
    final translation = offset();
    context.paintChild(child!, position + translation);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final translation = offset();
    transform.multiply(
      Matrix4.translationValues(translation.dx, translation.dy, 0),
    );
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      hitTestChildren(result, position: position);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: offset(),
        position: position,
        hitTest: (result, position) =>
            super.hitTestChildren(result, position: position),
      );
}

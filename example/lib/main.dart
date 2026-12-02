import 'package:drag_sortable_wrap/drag_sortable_wrap.dart';
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: SortExample()));

class SortExample extends StatefulWidget {
  const SortExample({super.key});

  @override
  State<SortExample> createState() => _SortExampleState();
}

class _SortExampleState extends State<SortExample> {
  List<String> words = ['Flutter', 'makes', 'beautiful', 'apps', 'fun'];
  List<String> tags = ['Dart', 'Design', 'Flutter', 'Accessibility', 'Widgets'];
  List<int> photos = [10, 11, 12, 13, 14];
  List<String> actions = ['Home', 'Favorite', 'Explore', 'Settings'];

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 4,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Drag sortable wrap'),
        bottom: const TabBar(
          isScrollable: true,
          tabs: [
            Tab(text: 'Words'),
            Tab(text: 'Tags / RTL'),
            Tab(text: 'Icons'),
            Tab(text: 'Images'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          _section(
            'Drag the words to form a sentence.',
            DragSortableWrap<String>(
              items: words,
              itemId: (word) => word,
              onReorder: (value) => setState(() => words = value),
              itemBuilder: (context, word, state) => Material(
                elevation: state == SortableItemState.dragging ? 8 : 0,
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(word),
                ),
              ),
            ),
          ),
          _section(
            'A right-to-left wrap with different tag widths.',
            Directionality(
              textDirection: TextDirection.rtl,
              child: DragSortableWrap<String>(
                items: tags,
                itemId: (tag) => tag,
                onReorder: (value) => setState(() => tags = value),
                itemBuilder: (context, tag, state) => Chip(label: Text(tag)),
              ),
            ),
          ),
          _section(
            'Use the handle to drag; the rest of the card remains interactive.',
            DragSortableWrap<String>(
              items: actions,
              itemId: (action) => action,
              useDragHandles: true,
              onReorder: (value) => setState(() => actions = value),
              itemBuilder: (context, action, state) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_outline),
                      const SizedBox(width: 8),
                      Text(action),
                      const SizedBox(width: 12),
                      const DragSortableHandle(child: Icon(Icons.drag_handle)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _section(
            'Network images have fixed constraints while they load.',
            DragSortableWrap<int>(
              items: photos,
              itemId: (id) => id,
              onReorder: (value) => setState(() => photos = value),
              itemBuilder: (context, id, state) => ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  'https://picsum.photos/id/$id/160/120',
                  width: 120,
                  height: 90,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 120,
                    height: 90,
                    color: Colors.blueGrey.shade100,
                    child: const Icon(Icons.image_not_supported),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _section(String description, Widget child) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Text(description), const SizedBox(height: 20), child],
    ),
  );
}

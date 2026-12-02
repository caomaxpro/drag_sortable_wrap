import 'dart:ui';

import 'package:drag_sortable_wrap/drag_sortable_wrap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

double percentile(List<int> values, double fraction) {
  values.sort();
  return values[((values.length - 1) * fraction).round()] / 1000;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final count in [20, 100, 300]) {
    testWidgets('drag performance with $count items', (tester) async {
      var items = List<int>.generate(count, (i) => i);
      final frames = <FrameTiming>[];
      void record(List<FrameTiming> timings) => frames.addAll(timings);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SafeArea(
              child: SingleChildScrollView(
                child: StatefulBuilder(
                  builder: (context, update) {
                    return DragSortableWrap<int>(
                      items: items,
                      itemId: (item) => item,
                      onReorder: (value) => update(() => items = value),
                      itemBuilder: (context, item, state) => Container(
                        key: state == SortableItemState.idle && item == 0
                            ? const ValueKey('first')
                            : null,
                        width: 90,
                        height: 56,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const FlutterLogo(size: 24),
                            const SizedBox(width: 4),
                            Text('$item'),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final start = tester.getCenter(find.byKey(const ValueKey('first')));
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(const Offset(24, 0));
      await tester.pump(const Duration(milliseconds: 16));
      binding.addTimingsCallback(record);
      for (var i = 0; i < 100; i++) {
        final phase = i % 40;
        final x = phase < 20 ? phase * 11.0 : (40 - phase) * 11.0;
        final y = (i ~/ 25).isEven ? 0.0 : 62.0;
        await gesture.moveTo(start + Offset(24 + x, y));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      binding.removeTimingsCallback(record);
      expect(frames, isNotEmpty, reason: 'Run this benchmark in profile mode.');
      final builds = frames
          .map((frame) => frame.buildDuration.inMicroseconds)
          .toList();
      final rasters = frames
          .map((frame) => frame.rasterDuration.inMicroseconds)
          .toList();
      final slow = frames
          .where(
            (frame) =>
                frame.buildDuration > const Duration(microseconds: 16667) ||
                frame.rasterDuration > const Duration(microseconds: 16667),
          )
          .length;
      debugPrint(
        'DRAG_BENCHMARK count=$count frames=${frames.length} '
        'build_p50_ms=${percentile(builds, .50).toStringAsFixed(2)} '
        'build_p95_ms=${percentile(builds, .95).toStringAsFixed(2)} '
        'raster_p95_ms=${percentile(rasters, .95).toStringAsFixed(2)} '
        'slow_60hz=$slow',
      );
    });
  }
}

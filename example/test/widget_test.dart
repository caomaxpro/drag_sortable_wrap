import 'package:drag_sortable_wrap_example/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('example shows word, tag and icon demonstrations', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SortExample()));
    expect(find.text('Flutter'), findsOneWidget);
    await tester.tap(find.text('Tags / RTL'));
    await tester.pumpAndSettle();
    expect(find.text('Accessibility'), findsOneWidget);
    await tester.tap(find.text('Icons'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.drag_handle), findsWidgets);
  });
}

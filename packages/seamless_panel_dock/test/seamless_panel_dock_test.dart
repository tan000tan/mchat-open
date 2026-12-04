import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seamless_panel_dock/seamless_panel_dock.dart';

void main() {
  testWidgets('SeamlessPanelDock switches modes and toggles expanded handle on tap', (
    WidgetTester tester,
  ) async {
    bool latestExpanded = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: <Widget>[
              const Expanded(child: SizedBox()),
              SeamlessPanelDock(
                mode: PanelDockMode.custom,
                keyboardHeight: 0,
                defaultHeight: 260,
                panelBuilder: (BuildContext ctx, bool expanded) {
                  latestExpanded = expanded;
                  return const Center(child: Text('Custom Panel'));
                },
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Custom Panel'), findsOneWidget);
    expect(latestExpanded, isFalse);

    // Tap the 24dp top drag handle to toggle expanded height
    final Finder handle = find.byType(GestureDetector).first;
    await tester.tap(handle);
    await tester.pumpAndSettle();
    expect(latestExpanded, isTrue);
  });

  testWidgets('ReorderableSlotGrid renders pinned leading slot and data items', (
    WidgetTester tester,
  ) async {
    final List<String> items = <String>['A', 'B', 'C'];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReorderableSlotGrid<String>(
            items: items,
            leadingSlot: const Icon(Icons.add),
            itemBuilder: (_, String item, _) => Center(child: Text(item)),
            onReorder: (_, _) {},
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.add), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('C'), findsOneWidget);
  });

  testWidgets('TopFadeScrollContainer wraps child with BlendMode.dstIn ShaderMask', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TopFadeScrollContainer(
            fadeHeight: 64,
            child: ListView(children: const <Widget>[Text('Item 1')]),
          ),
        ),
      ),
    );
    final Finder shader = find.byWidgetPredicate(
      (Widget w) => w is ShaderMask && w.blendMode == BlendMode.dstIn,
    );
    expect(shader, findsOneWidget);
    expect(find.text('Item 1'), findsOneWidget);
  });
}

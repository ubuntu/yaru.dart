import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yaru/src/widgets/yaru_expandable.dart';
import 'package:yaru/src/widgets/yaru_expansion_panel.dart';
import 'package:yaru/src/widgets/yaru_icon_button.dart';

const kHeaderText = 'Lorem ipsum dolor sit amet';
const kContentText =
    'Consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua.';

void main() {
  testWidgets('the expand button has a name and reports its expanded state', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: YaruExpandable(
            header: Text(kHeaderText),
            child: Text(kContentText),
          ),
        ),
      ),
    );

    final button = find.byType(YaruIconButton);
    void expectButton(String label, Tristate expanded) {
      final data = tester.getSemantics(button).getSemanticsData();
      expect(data.label, label);
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isFocused, Tristate.isTrue);
      expect(data.flagsCollection.isExpanded, expanded);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
    }

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expectButton('Expand', Tristate.isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expectButton('Collapse', Tristate.isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expectButton('Expand', Tristate.isFalse);

    final header = tester
        .getSemantics(find.text(kHeaderText))
        .getSemanticsData();
    expect(header.label, kHeaderText);
    expect(header.hasAction(SemanticsAction.tap), isFalse);
  });

  testWidgets('an expansion panel uses the custom icon label only once', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: YaruExpansionPanel(
            headers: const [Text(kHeaderText)],
            children: const [Text(kContentText)],
            expandIconBuilder: (expanded) => Icon(
              Icons.chevron_right,
              semanticLabel: expanded ? 'Hide details' : 'Expand',
            ),
          ),
        ),
      ),
    );

    final button = find.byType(YaruIconButton);
    expect(tester.getSemantics(button).label, 'Expand');

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(button).label, 'Hide details');
  });

  testWidgets('a custom expand button label works with a custom icon', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: YaruExpandable(
            header: TextButton(
              onPressed: () {},
              child: const Text('Edit details'),
            ),
            expandIcon: const Icon(Icons.add, semanticLabel: 'Add'),
            expandIconSemanticLabel: 'Toggle details',
            child: const Text(kContentText),
          ),
        ),
      ),
    );

    final expandButton = tester.getSemantics(find.byType(YaruIconButton));
    final headerButton = tester.getSemantics(find.byType(TextButton));
    expect(expandButton.label, 'Toggle details');
    expect(headerButton.label, 'Edit details');
    expect(headerButton.id, isNot(expandButton.id));
    expect(
      headerButton.getSemanticsData().hasAction(SemanticsAction.tap),
      isTrue,
    );
  });

  testWidgets('icon is tappable', (tester) async {
    var isExpanded = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: YaruExpandable(
            isExpanded: isExpanded,
            onChange: (value) => isExpanded = value,
            usePadding: true,
            header: const Text(kHeaderText),
            child: const Text(kContentText),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(YaruExpandable), findsOneWidget);
    expect(find.byType(YaruIconButton), findsOneWidget);
    expect(find.text(kHeaderText), findsOneWidget);
    expect(isExpanded, isFalse);

    await tester.tap(find.byType(YaruIconButton));
    await tester.pumpAndSettle();
    expect(isExpanded, isTrue);

    await tester.tap(find.byType(YaruIconButton));
    await tester.pumpAndSettle();
    expect(isExpanded, isFalse);
  });

  testWidgets('header text is tappable', (tester) async {
    var isExpanded = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: YaruExpandable(
            isExpanded: isExpanded,
            onChange: (value) => isExpanded = value,
            usePadding: true,
            header: const Text(kHeaderText),
            child: const Text(kContentText),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(YaruExpandable), findsOneWidget);
    expect(find.byType(YaruIconButton), findsOneWidget);
    expect(find.text(kHeaderText), findsOneWidget);
    expect(isExpanded, isFalse);

    await tester.tap(find.text(kHeaderText));
    await tester.pumpAndSettle();
    expect(isExpanded, isTrue);

    await tester.tap(find.text(kHeaderText));
    await tester.pumpAndSettle();
    expect(isExpanded, isFalse);
  });

  testWidgets('header background is tappable', (tester) async {
    var isExpanded = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: YaruExpandable(
            isExpanded: isExpanded,
            onChange: (value) => isExpanded = value,
            usePadding: true,
            header: const Text(kHeaderText),
            child: const Text(kContentText),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(YaruExpandable), findsOneWidget);
    expect(find.byType(YaruIconButton), findsOneWidget);
    expect(find.text(kHeaderText), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text(kHeaderText),
        matching: find.byType(GestureDetector),
      ),
      findsOneWidget,
    );
    expect(isExpanded, isFalse);

    await tester.tap(
      find.ancestor(
        of: find.text(kHeaderText),
        matching: find.byType(GestureDetector),
      ),
    );
    await tester.pumpAndSettle();
    expect(isExpanded, isTrue);

    await tester.tap(
      find.ancestor(
        of: find.text(kHeaderText),
        matching: find.byType(GestureDetector),
      ),
    );
    await tester.pumpAndSettle();
    expect(isExpanded, isFalse);
  });
}

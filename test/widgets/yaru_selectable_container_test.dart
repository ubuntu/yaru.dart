import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yaru/yaru.dart';

void main() {
  testWidgets('- YaruImageTile Test', (tester) async {
    var selected = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(primarySwatch: Colors.red),
        home: Scaffold(
          body: YaruSelectableContainer(
            selected: true,
            child: kIsWeb
                ? Image.network(
                    'assets/ubuntuhero.jpg',
                    filterQuality: FilterQuality.low,
                    fit: BoxFit.fill,
                  )
                : Image.file(
                    File('assets/ubuntuhero.jpg'),
                    filterQuality: FilterQuality.low,
                    fit: BoxFit.fill,
                  ),
            onTap: () => selected = !selected,
          ),
        ),
      ),
    );

    expect(find.byType(YaruSelectableContainer), findsOneWidget);
  });

  testWidgets('exposes selected state in semantics and updates on activation', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();

    try {
      var secondSelected = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Row(
                children: [
                  YaruSelectableContainer(
                    selected: !secondSelected,
                    onTap: () =>
                        setState(() => secondSelected = !secondSelected),
                    child: const Text('First'),
                  ),
                  YaruSelectableContainer(
                    selected: secondSelected,
                    hasFocusBorder: true,
                    onTap: () =>
                        setState(() => secondSelected = !secondSelected),
                    child: const Text('Second'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      final firstFinder = find.byType(YaruSelectableContainer).first;
      final secondFinder = find.byType(YaruSelectableContainer).last;

      expect(
        tester.getSemantics(firstFinder),
        matchesSemantics(
          label: 'First',
          hasSelectedState: true,
          isSelected: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      expect(
        tester.getSemantics(secondFinder),
        matchesSemantics(
          label: 'Second',
          hasSelectedState: true,
          isSelected: false,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(
        tester.getSemantics(firstFinder),
        matchesSemantics(
          label: 'First',
          hasSelectedState: true,
          isSelected: false,
          isFocusable: true,
          isFocused: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      expect(
        tester.getSemantics(secondFinder),
        matchesSemantics(
          label: 'Second',
          hasSelectedState: true,
          isSelected: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets('exposes selected state when wrapping an image child', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();

    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: YaruSelectableContainer(
              selected: true,
              onTap: () {},
              child: Semantics(
                image: true,
                label: 'Sample image',
                child: const SizedBox(width: 100, height: 100),
              ),
            ),
          ),
        ),
      );

      expect(
        tester.getSemantics(find.byType(YaruSelectableContainer)),
        matchesSemantics(
          label: 'Sample image',
          hasSelectedState: true,
          isSelected: true,
          isImage: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets('exposes selected state when onTap is null', (tester) async {
    final handle = tester.ensureSemantics();

    try {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                YaruSelectableContainer(selected: true, child: Text('Active')),
                YaruSelectableContainer(
                  selected: false,
                  child: Text('Inactive'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(
        tester.getSemantics(find.byType(YaruSelectableContainer).first),
        matchesSemantics(
          label: 'Active',
          hasSelectedState: true,
          isSelected: true,
        ),
      );
      expect(
        tester.getSemantics(find.byType(YaruSelectableContainer).last),
        matchesSemantics(
          label: 'Inactive',
          hasSelectedState: true,
          isSelected: false,
        ),
      );
    } finally {
      handle.dispose();
    }
  });
}

import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yaru/yaru.dart';

void main() {
  testWidgets('YaruSearchButton exposes default and custom accessible names', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: YaruSearchButton(searchActive: false, onPressed: () {}),
          ),
        ),
      );

      final buttonFinder = find.descendant(
        of: find.byType(YaruSearchButton),
        matching: find.byType(IconButton),
      );
      var data = tester.getSemantics(buttonFinder).getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.label, 'Search');
      expect(data.flagsCollection.isSelected, Tristate.isFalse);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: YaruSearchButton(searchActive: true, onPressed: () {}),
          ),
        ),
      );
      data = tester.getSemantics(buttonFinder).getSemanticsData();
      expect(data.label, 'Search');
      expect(data.flagsCollection.isSelected, Tristate.isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: YaruSearchButton(
              searchActive: true,
              semanticLabel: 'Open search',
              selectedSemanticLabel: 'Close search',
              onPressed: () {},
            ),
          ),
        ),
      );
      data = tester.getSemantics(buttonFinder).getSemanticsData();
      expect(data.label, 'Close search');
    } finally {
      handle.dispose();
    }
  });

  testWidgets(
    'YaruSearchButton keeps accessible name when disabled or custom',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: YaruSearchButton(icon: Icon(Icons.search), onPressed: null),
            ),
          ),
        );

        final buttonFinder = find.descendant(
          of: find.byType(YaruSearchButton),
          matching: find.byType(IconButton),
        );
        var data = tester.getSemantics(buttonFinder).getSemanticsData();
        expect(data.flagsCollection.isButton, isTrue);
        expect(data.flagsCollection.isEnabled, Tristate.isFalse);
        expect(data.label, 'Search');

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: YaruSearchButton(
                searchActive: true,
                selectedIcon: const Icon(Icons.close),
                onPressed: () {},
              ),
            ),
          ),
        );
        data = tester.getSemantics(buttonFinder).getSemanticsData();
        expect(data.label, 'Search');

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: YaruSearchButton(
                icon: const Icon(
                  Icons.find_in_page,
                  semanticLabel: 'Find text',
                ),
                onPressed: () {},
              ),
            ),
          ),
        );
        data = tester.getSemantics(buttonFinder).getSemanticsData();
        expect(data.label, 'Find text');
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets('YaruSearchField exposes distinguishable field and clear names', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: YaruSearchField(text: 'query', onClear: () {}),
          ),
        ),
      );

      final textFieldData = tester
          .getSemantics(find.byType(TextField))
          .getSemanticsData();
      final editableData = tester
          .getSemantics(find.byType(EditableText))
          .getSemanticsData();
      final clearButtonData = tester
          .getSemantics(find.byType(IconButton))
          .getSemanticsData();
      expect(textFieldData.flagsCollection.isTextField, isTrue);
      expect(editableData.flagsCollection.isTextField, isTrue);
      expect(editableData.label, 'Search');
      expect(textFieldData.label, 'Search');
      expect(clearButtonData.flagsCollection.isButton, isTrue);
      expect(clearButtonData.label, 'Clear text');
      expect(clearButtonData.label, isNot(equals(textFieldData.label)));
      expect(find.semantics.byLabel('Search'), findsOne);
      expect(find.semantics.byLabel('Clear text'), findsOne);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final clearElement = find.byType(IconButton).evaluate().single;
      final clearFocusNode = Focus.of(clearElement);
      expect(clearFocusNode.hasFocus, isTrue);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('YaruSearchField keeps single label across hintText and typing', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: YaruSearchField(
              hintText: 'Filter packages',
              clearIcon: const Icon(Icons.close),
              onClear: () {},
            ),
          ),
        ),
      );

      expect(
        tester.getSemantics(find.byType(TextField)).getSemanticsData().label,
        'Filter packages',
      );
      expect(find.semantics.byLabel('Filter packages'), findsOne);

      // Single frame after typing (before 167ms hint fade settles): no duplication.
      await tester.enterText(find.byType(TextField), 'ubuntu');
      await tester.pump();

      expect(
        tester.getSemantics(find.byType(TextField)).getSemanticsData().label,
        'Filter packages',
      );
      expect(
        tester.getSemantics(find.byType(IconButton)).getSemanticsData().label,
        'Clear text',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: YaruSearchField(
              key: const ValueKey('custom-both'),
              hintText: 'Filter by name',
              semanticLabel: 'Search packages',
              clearIconSemanticLabel: 'Reset filter',
              clearIcon: const Icon(Icons.close),
              onClear: () {},
            ),
          ),
        ),
      );

      expect(
        tester.getSemantics(find.byType(TextField)).getSemanticsData().label,
        'Search packages',
      );

      await tester.enterText(find.byType(TextField), 'yaru');
      await tester.pump();

      expect(
        tester.getSemantics(find.byType(TextField)).getSemanticsData().label,
        'Search packages',
      );
      expect(
        tester.getSemantics(find.byType(IconButton)).getSemanticsData().label,
        'Reset filter',
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets('YaruSearchField handles null onClear and controller swap', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final firstController = TextEditingController();
    final secondController = TextEditingController();
    addTearDown(firstController.dispose);
    addTearDown(secondController.dispose);

    try {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: YaruSearchField(text: 'readonly-clear')),
        ),
      );
      expect(find.byType(IconButton), findsNothing);
      expect(
        tester.getSemantics(find.byType(TextField)).getSemanticsData().label,
        'Search',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: YaruSearchField(
              key: const ValueKey('swapped'),
              controller: firstController,
              onClear: () {},
            ),
          ),
        ),
      );
      expect(find.byType(IconButton), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: YaruSearchField(
              key: const ValueKey('swapped'),
              controller: secondController,
              onClear: () {},
            ),
          ),
        ),
      );

      secondController.text = 'updated';
      await tester.pump();
      expect(find.semantics.byLabel('Clear text'), findsOne);

      firstController.text = 'stale';
      await tester.pump();
      expect(find.semantics.byLabel('Clear text'), findsOne);
    } finally {
      handle.dispose();
    }
  });

  testWidgets(
    'YaruSearchTitleField exposes defaults, toggling, and overrides',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        var active = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  return YaruSearchTitleField(
                    searchActive: active,
                    text: 'filter',
                    title: const Text('Title'),
                    onClear: () {},
                    onSearchActive: () => setState(() => active = !active),
                  );
                },
              ),
            ),
          ),
        );

        final searchButtonFinder = find.descendant(
          of: find.byType(YaruSearchButton),
          matching: find.byType(IconButton),
        );
        expect(
          tester.getSemantics(searchButtonFinder).getSemanticsData().label,
          'Search',
        );
        expect(find.byType(TextField), findsNothing);

        await tester.tap(searchButtonFinder);
        await tester.pump();

        expect(
          tester.getSemantics(find.byType(TextField)).getSemanticsData().label,
          'Search',
        );
        expect(
          tester
              .getSemantics(
                find.descendant(
                  of: find.byType(YaruSearchField),
                  matching: find.byType(IconButton),
                ),
              )
              .getSemanticsData()
              .label,
          'Clear text',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: YaruSearchTitleField(
                key: const ValueKey('custom-title-search'),
                searchActive: true,
                text: 'filter',
                title: const Text('Title'),
                searchIcon: const Icon(Icons.search),
                clearIcon: const Icon(Icons.close),
                semanticLabel: 'Search items',
                clearIconSemanticLabel: 'Clear items',
                searchSemanticLabel: 'Open search',
                selectedSearchSemanticLabel: 'Close search',
                onClear: () {},
                onSearchActive: () {},
              ),
            ),
          ),
        );

        expect(
          tester.getSemantics(searchButtonFinder).getSemanticsData().label,
          'Close search',
        );
        expect(
          tester.getSemantics(find.byType(TextField)).getSemanticsData().label,
          'Search items',
        );
        expect(
          tester
              .getSemantics(
                find.descendant(
                  of: find.byType(YaruSearchField),
                  matching: find.byType(IconButton),
                ),
              )
              .getSemanticsData()
              .label,
          'Clear items',
        );
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets(
    'YaruSearchField clear button updates interactively and clears text',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        var cleared = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: YaruSearchField(onClear: () => cleared = true),
            ),
          ),
        );

        expect(find.semantics.byLabel('Search'), findsOne);
        expect(find.semantics.byLabel('Clear text'), findsNothing);

        await tester.enterText(find.byType(TextField), 'terminal');
        await tester.pump();

        final clearFinder = find.semantics.byLabel('Clear text');
        expect(clearFinder, findsOne);
        tester.semantics.performAction(clearFinder, SemanticsAction.tap);
        await tester.pump();

        expect(cleared, isTrue);
        expect(find.semantics.byLabel('Clear text'), findsNothing);
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets(
    'Search field controls use localized MaterialLocalizations labels',
    (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('fr'),
            supportedLocales: const [Locale('en'), Locale('fr')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: Column(
                children: [
                  YaruSearchButton(onPressed: () {}),
                  YaruSearchField(text: 'bonjour', onClear: () {}),
                ],
              ),
            ),
          ),
        );

        final context = tester.element(find.byType(YaruSearchButton));
        final localizations = MaterialLocalizations.of(context);
        expect(
          find.semantics.byLabel(localizations.searchFieldLabel),
          findsNWidgets(2),
        );
        expect(
          find.semantics.byLabel(localizations.clearButtonTooltip),
          findsOne,
        );
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets('themed search hint tracks focused state', (tester) async {
    final normal = Colors.blue;
    final focused = Colors.red;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InputDecorationTheme(
            data: InputDecorationThemeData(
              hintStyle: WidgetStateTextStyle.resolveWith(
                (states) => TextStyle(
                  color: states.contains(WidgetState.focused)
                      ? focused
                      : normal,
                ),
              ),
            ),
            child: const YaruSearchField(hintText: 'A hint', autofocus: false),
          ),
        ),
      ),
    );
    Color? hintColor() => tester.widget<Text>(find.text('A hint')).style?.color;
    expect(hintColor(), normal);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(hintColor(), focused);
  });

  testWidgets('decorated custom search icon keeps its existing name', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: YaruSearchButton(
            onPressed: () {},
            icon: const Padding(
              padding: EdgeInsets.all(2),
              child: Icon(Icons.search, semanticLabel: 'Find package'),
            ),
          ),
        ),
      ),
    );
    final label = tester
        .getSemantics(find.byType(IconButton))
        .getSemanticsData()
        .label;
    handle.dispose();
    expect(label, 'Find package');
  });
}

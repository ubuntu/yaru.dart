import 'dart:ui' show Tristate;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yaru/yaru.dart';

SemanticsFinder _namedButton(String label) => find.semantics.byPredicate(
  (node) => node.label == label && node.flagsCollection.isButton,
);

SemanticsFinder _namedField(String label) => find.semantics.byPredicate(
  (node) => node.label == label && node.flagsCollection.isTextField,
);

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(body: Center(child: child)),
  ),
);

class _TestLocalizations extends DefaultMaterialLocalizations {
  const _TestLocalizations();

  @override
  String get searchFieldLabel => 'Suchen';

  @override
  String get clearButtonTooltip => 'Text entfernen';
}

class _TestLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _TestLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture(const _TestLocalizations());

  @override
  bool shouldReload(_TestLocalizationsDelegate old) => false;
}

void main() {
  testWidgets('search controls expose names and retain them after input', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      Column(
        children: [
          YaruSearchButton(searchActive: false, onPressed: () {}),
          YaruSearchField(autofocus: false, onClear: () {}),
        ],
      ),
    );

    expect(_namedButton('Search'), findsOne);
    expect(_namedField('Search'), findsOne);
    await tester.enterText(find.byType(TextField), 'query');
    await tester.pump();
    expect(_namedField('Search'), findsOne);
    expect(_namedButton('Clear text'), findsOne);
    semantics.dispose();
  });

  testWidgets('localized defaults and hint provide field and button names', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [_TestLocalizationsDelegate()],
        home: Scaffold(
          body: Column(
            children: [
              YaruSearchButton(searchActive: false, onPressed: () {}),
              YaruSearchField(
                autofocus: false,
                hintText: 'Find apps',
                onClear: () {},
              ),
            ],
          ),
        ),
      ),
    );
    expect(_namedButton('Suchen'), findsOne);
    expect(_namedField('Find apps'), findsOne);
    expect(
      tester.widget<TextField>(find.byType(TextField)).decoration?.hintText,
      'Find apps',
    );
    await tester.enterText(find.byType(TextField), 'query');
    await tester.pumpAndSettle();
    expect(_namedField('Find apps'), findsOne);
    expect(_namedButton('Text entfernen'), findsOne);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(_namedField('Find apps'), findsOne);
    semantics.dispose();
  });

  testWidgets('custom icons and labels name the buttons', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      Column(
        children: [
          YaruSearchButton(
            searchActive: true,
            onPressed: () {},
            semanticLabel: 'Open search',
            selectedSemanticLabel: 'Close search',
            icon: const Icon(Icons.search, semanticLabel: 'Old icon'),
            selectedIcon: const Icon(Icons.close, semanticLabel: 'Old icon'),
          ),
          YaruSearchField(
            text: 'query',
            autofocus: false,
            onClear: () {},
            clearIcon: const Icon(Icons.close, semanticLabel: 'Old clear'),
            clearIconSemanticLabel: 'Clear query',
          ),
        ],
      ),
    );
    expect(_namedButton('Close search'), findsOne);
    expect(_namedButton('Clear query'), findsOne);
    expect(find.semantics.byLabel('Old icon'), findsNothing);
    expect(find.semantics.byLabel('Old clear'), findsNothing);
    expect(
      _namedButton('Close search').evaluate().single.flagsCollection.isSelected,
      Tristate.isTrue,
    );
    semantics.dispose();
  });

  testWidgets('title field names its controls even with custom icons', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      YaruSearchTitleField(
        searchActive: true,
        title: const Text('Title'),
        text: 'query',
        autoFocus: false,
        onClear: () {},
        hintText: 'Find apps',
        searchIcon: const Icon(Icons.search),
        clearIcon: const Icon(Icons.clear),
      ),
    );
    expect(_namedButton('Search'), findsOne);
    expect(_namedField('Find apps'), findsOne);
    expect(_namedButton('Clear text'), findsOne);
    semantics.dispose();
  });

  testWidgets('Tab reaches field and clear button; Escape clears the text', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'query');
    addTearDown(controller.dispose);
    var clears = 0;
    await _pump(
      tester,
      Column(
        children: [
          YaruSearchButton(searchActive: false, onPressed: () {}),
          YaruSearchField(
            controller: controller,
            autofocus: false,
            onClear: () => clears++,
          ),
        ],
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<YaruSearchButton>(),
      isNotNull,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<EditableText>(),
      isNotNull,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(clears, greaterThan(0));
    controller.text = 'query';
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<IconButton>(),
      isNotNull,
    );
    final previousClears = clears;
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(clears, previousClears + 1);
  });

  testWidgets('caller focus nodes stay requestable and restore traversal', (
    tester,
  ) async {
    final first = FocusNode();
    final second = FocusNode(skipTraversal: true);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await _pump(tester, YaruSearchField(focusNode: first, autofocus: false));
    expect(first.skipTraversal, isTrue);
    first.requestFocus();
    await tester.pump();
    expect(first.hasPrimaryFocus, isTrue);
    await _pump(tester, YaruSearchField(focusNode: second, autofocus: false));
    expect(first.skipTraversal, isFalse);
    expect(second.skipTraversal, isTrue);
    await _pump(tester, const SizedBox());
    expect(second.skipTraversal, isTrue);
    await _pump(tester, YaruSearchField(focusNode: first, autofocus: false));
    await _pump(tester, const SizedBox());
    expect(first.skipTraversal, isFalse);
  });
}

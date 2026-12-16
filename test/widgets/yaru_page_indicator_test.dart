import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yaru/yaru.dart';

import '../yaru_golden_tester.dart';

void main() {
  Finder dotAt(int index) => find
      .descendant(
        of: find.byType(YaruPageIndicatorItem).at(index),
        matching: find.byType(DecoratedBox),
      )
      .first;

  Future<void> pumpIndicator(WidgetTester tester, Widget indicator) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Center(child: indicator)),
      ),
    );
  }

  testWidgets('selected dot is larger than unselected dots', (tester) async {
    await pumpIndicator(tester, YaruPageIndicator(length: 3, page: 1));

    expect(tester.getSize(dotAt(0)), const Size.square(8));
    expect(tester.getSize(dotAt(1)), const Size.square(12));
    expect(tester.getSize(dotAt(2)), const Size.square(8));
  });

  testWidgets('dot size scales with dotSize', (tester) async {
    await pumpIndicator(
      tester,
      YaruPageIndicator(length: 2, page: 0, dotSize: 24),
    );

    expect(tester.getSize(dotAt(0)), const Size.square(24));
    expect(tester.getSize(dotAt(1)), const Size.square(16));
  });

  testWidgets('explicit item size is not changed', (tester) async {
    await pumpIndicator(
      tester,
      YaruPageIndicator.builder(
        length: 2,
        page: 0,
        itemBuilder: (index, selectedIndex, length) => YaruPageIndicatorItem(
          selected: index == selectedIndex,
          size: const Size.square(12),
        ),
      ),
    );

    expect(tester.getSize(dotAt(0)), const Size.square(12));
    expect(tester.getSize(dotAt(1)), const Size.square(12));
  });

  testWidgets('animated item settles at the new size', (tester) async {
    Widget build(bool selected) => MaterialApp(
      home: Center(
        child: SizedBox.square(
          dimension: 12,
          child: YaruPageIndicatorItem(
            selected: selected,
            animationDuration: const Duration(milliseconds: 100),
          ),
        ),
      ),
    );

    await tester.pumpWidget(build(false));
    expect(tester.getSize(dotAt(0)), const Size.square(8));

    await tester.pumpWidget(build(true));
    await tester.pumpAndSettle();
    expect(tester.getSize(dotAt(0)), const Size.square(12));
  });

  testWidgets('default item uses the indicator animation', (tester) async {
    const duration = Duration(milliseconds: 100);
    Widget build(int page) =>
        YaruPageIndicator(length: 2, page: page, animationDuration: duration);

    await pumpIndicator(tester, build(0));
    await pumpIndicator(tester, build(1));
    await tester.pump(duration ~/ 2);

    final midway = tester.getSize(dotAt(1)).width;
    expect(midway, greaterThan(8));
    expect(midway, lessThan(12));

    await tester.pumpAndSettle();
    expect(tester.getSize(dotAt(1)), const Size.square(12));
  });

  testWidgets('whole item slot is the tap target', (tester) async {
    int? tapped;
    await pumpIndicator(
      tester,
      YaruPageIndicator(length: 3, page: 0, onTap: (page) => tapped = page),
    );

    final slot = find.ancestor(
      of: find.byType(YaruPageIndicatorItem).at(2),
      matching: find.byType(GestureDetector),
    );
    final rect = tester.getRect(slot.first);
    expect(rect.size, const Size.square(12));

    // Outside the 8px unselected dot, inside the 12px slot.
    await tester.tapAt(rect.topLeft + const Offset(1, 1));
    expect(tapped, 2);
  });

  testWidgets('carousel indicator distinguishes the selected dot by size', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: YaruCarousel(
            height: 200,
            width: 400,
            children: List.generate(3, (_) => const SizedBox.expand()),
          ),
        ),
      ),
    );

    expect(tester.getSize(dotAt(0)), const Size.square(12));
    expect(tester.getSize(dotAt(1)), const Size.square(8));
    expect(tester.getSize(dotAt(2)), const Size.square(8));
  });

  group('semantics', () {
    testWidgets('dots are named tabs and only the current one is selected', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpIndicator(
        tester,
        YaruPageIndicator(length: 3, page: 1, onTap: (_) {}),
      );

      expect(
        tester.getSemantics(find.bySemanticsLabel('Page 1 of 3')),
        isSemantics(
          role: SemanticsRole.tab,
          isButton: true,
          isEnabled: true,
          isSelected: false,
          isFocusable: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Page 2 of 3')),
        isSemantics(
          role: SemanticsRole.tab,
          isButton: true,
          isSelected: true,
          isFocusable: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(
          find.ancestor(
            of: find.byType(YaruPageIndicatorItem).first,
            matching: find.byType(Row),
          ),
        ),
        isSemantics(role: SemanticsRole.tabBar),
      );
      handle.dispose();
    });

    testWidgets('dots are labelled but not buttons without onTap', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpIndicator(tester, YaruPageIndicator(length: 3, page: 1));

      expect(
        tester.getSemantics(find.bySemanticsLabel('Page 2 of 3')),
        isSemantics(
          role: SemanticsRole.none,
          isSelected: true,
          isButton: false,
          hasEnabledState: false,
          isFocusable: false,
          hasTapAction: false,
        ),
      );
      handle.dispose();
    });

    testWidgets('semanticLabelBuilder overrides the label', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpIndicator(
        tester,
        YaruPageIndicator(
          length: 2,
          page: 0,
          onTap: (_) {},
          semanticLabelBuilder: (context, page, length) =>
              'Slide $page/$length',
        ),
      );

      expect(find.bySemanticsLabel('Slide 1/2'), findsOneWidget);
      expect(find.bySemanticsLabel('Page 1 of 2'), findsNothing);
      handle.dispose();
    });

    testWidgets('text fallback has one label and hides the text', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 40,
                child: YaruPageIndicator(length: 5, page: 2, onTap: (_) {}),
              ),
            ),
          ),
        ),
      );

      expect(find.text('3/5'), findsOneWidget);
      expect(find.bySemanticsLabel('Page 3 of 5'), findsOneWidget);
      expect(find.bySemanticsLabel('3/5'), findsNothing);
      handle.dispose();
    });
  });

  group('keyboard', () {
    final before = UniqueKey();
    final after = UniqueKey();

    Future<List<int>> pumpFocusable(
      WidgetTester tester, {
      int page = 1,
      int length = 4,
      TextDirection textDirection = TextDirection.ltr,
    }) async {
      final tapped = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: textDirection,
            child: Scaffold(
              body: Column(
                children: [
                  TextButton(
                    key: before,
                    onPressed: () {},
                    child: const Text(''),
                  ),
                  YaruPageIndicator(
                    length: length,
                    page: page,
                    onTap: tapped.add,
                  ),
                  TextButton(
                    key: after,
                    onPressed: () {},
                    child: const Text(''),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      return tapped;
    }

    int? focusedDot() {
      final focused = FocusManager.instance.primaryFocus;
      if (focused == null) return null;
      final items = find.byType(YaruPageIndicatorItem).evaluate();
      for (var i = 0; i < items.length; i++) {
        if (Focus.of(items.elementAt(i)) == focused) return i;
      }
      return null;
    }

    bool focusIsIn(WidgetTester tester, Key key) {
      final context = FocusManager.instance.primaryFocus?.context;
      if (context == null) return false;
      return find
          .ancestor(
            of: find.byElementPredicate((element) => element == context),
            matching: find.byKey(key),
          )
          .evaluate()
          .isNotEmpty;
    }

    Future<void> tabToIndicator(WidgetTester tester) async {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }

    testWidgets('the dots are one tab stop that lands on the current page', (
      tester,
    ) async {
      await pumpFocusable(tester, page: 2);

      await tabToIndicator(tester);
      expect(focusedDot(), 2);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(focusedDot(), isNull);
      expect(focusIsIn(tester, after), true);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(focusedDot(), 2);
    });

    testWidgets('arrows move focus without wrapping or changing the page', (
      tester,
    ) async {
      final tapped = await pumpFocusable(tester, page: 1);
      await tabToIndicator(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(focusedDot(), 2);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(focusedDot(), 3);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(focusedDot(), 2);
      expect(tapped, isEmpty);
    });

    testWidgets('Home and End jump to the first and last dot', (tester) async {
      await pumpFocusable(tester, page: 1);
      await tabToIndicator(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(focusedDot(), 3);

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(focusedDot(), 0);
    });

    testWidgets('Enter and Space activate the focused dot', (tester) async {
      final tapped = await pumpFocusable(tester, page: 1);
      await tabToIndicator(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(tapped, [2, 3]);
    });

    testWidgets('arrows are mirrored and Home stays logical in RTL', (
      tester,
    ) async {
      await pumpFocusable(tester, page: 1, textDirection: TextDirection.rtl);
      await tabToIndicator(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(focusedDot(), 2);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(focusedDot(), 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(focusedDot(), 0);
    });

    testWidgets('the tab stop follows the page while focus is outside', (
      tester,
    ) async {
      await pumpFocusable(tester, page: 0);
      await pumpFocusable(tester, page: 3);

      await tabToIndicator(tester);
      expect(focusedDot(), 3);
    });

    testWidgets('removing the focused dot keeps the dots reachable', (
      tester,
    ) async {
      await pumpFocusable(tester, page: 3);
      await tabToIndicator(tester);
      expect(focusedDot(), 3);

      await pumpFocusable(tester, page: 1, length: 2);
      await tester.pump();

      for (var i = 0; i < 4 && focusedDot() == null; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(tester.takeException(), isNull);
      expect(focusedDot(), 1);
    });

    testWidgets('the dots are not focusable without onTap', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                TextButton(
                  key: before,
                  onPressed: () {},
                  child: const Text(''),
                ),
                YaruPageIndicator(length: 4, page: 1),
                TextButton(key: after, onPressed: () {}, child: const Text('')),
              ],
            ),
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(focusIsIn(tester, after), true);
    });
  });

  testWidgets(
    'golden images',
    (tester) async {
      final variant = goldenVariant.currentValue!;
      final (:page, :width, :itemSize) = variant.value!;

      await tester.pumpScaffold(
        YaruPageIndicator.builder(
          length: 5,
          page: page,
          itemBuilder: itemSize == null
              ? null
              : (index, selectedIndex, _) => YaruPageIndicatorItem(
                  selected: index == selectedIndex,
                  size: itemSize,
                ),
        ),
        themeMode: variant.themeMode,
        size: Size(width, 40),
      );

      await expectLater(
        find.byType(YaruPageIndicator),
        matchesGoldenFile('goldens/yaru_page_indicator-${variant.label}.png'),
      );
    },
    variant: goldenVariant,
    tags: 'golden',
  );
}

final goldenVariant = ValueVariant({
  ...goldenThemeVariants('first', (page: 0, width: 300.0, itemSize: null)),
  ...goldenThemeVariants('middle', (page: 2, width: 300.0, itemSize: null)),
  ...goldenThemeVariants('last', (page: 4, width: 300.0, itemSize: null)),
  // Too narrow for the dots, so the text fallback is shown.
  ...goldenThemeVariants('text', (page: 2, width: 100.0, itemSize: null)),
  ...goldenThemeVariants('explicit-size', (
    page: 2,
    width: 300.0,
    itemSize: const Size.square(12),
  )),
});

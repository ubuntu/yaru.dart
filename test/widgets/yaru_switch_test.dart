import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yaru/yaru.dart';

import '../yaru_golden_tester.dart';

void main() {
  testWidgets('switch and radio expose distinct semantics states', (
    tester,
  ) async {
    final semanticsHandle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              YaruSwitch(value: false, onChanged: (_) {}),
              YaruSwitch(value: true, onChanged: (_) {}),
              YaruRadio<int>(value: 1, groupValue: 1, onChanged: (_) {}),
            ],
          ),
        ),
      ),
    );

    final switches = find.byType(YaruSwitch);
    final offSemantics = tester.getSemantics(switches.at(0)).getSemanticsData();
    final onSemantics = tester.getSemantics(switches.at(1)).getSemanticsData();
    final radioSemantics = tester
        .getSemantics(find.byType(YaruRadio<int>))
        .getSemanticsData();

    expect(offSemantics.flagsCollection.isChecked, CheckedState.none);
    expect(onSemantics.flagsCollection.isChecked, CheckedState.none);
    expect(offSemantics.flagsCollection.isToggled, Tristate.isFalse);
    expect(onSemantics.flagsCollection.isToggled, Tristate.isTrue);
    expect(radioSemantics.flagsCollection.isChecked, CheckedState.isTrue);
    expect(radioSemantics.flagsCollection.isToggled, Tristate.none);
    semanticsHandle.dispose();
  });

  testWidgets('the switch react to taps', (tester) async {
    bool? changedValue;
    Widget builder({required bool initialValue}) {
      return MaterialApp(
        home: Scaffold(
          body: YaruSwitch(
            value: initialValue,
            onChanged: (v) => changedValue = v,
          ),
        ),
      );
    }

    final switchFinder = find.byType(YaruSwitch);

    await tester.pumpWidget(builder(initialValue: false));
    await tester.tap(switchFinder);
    expect(changedValue, isTrue);

    await tester.pumpWidget(builder(initialValue: true));
    await tester.tap(switchFinder);
    expect(changedValue, isFalse);
  });

  testWidgets('mouse cursor changes depending on the state', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              YaruSwitch(value: false, onChanged: (_) {}),
              const YaruSwitch(value: false, onChanged: null),
            ],
          ),
        ),
      ),
    );

    final gesture = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
      pointer: 1,
    );
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    await gesture.moveTo(
      tester.getCenter(
        find.byWidgetPredicate(
          (widget) => widget is YaruSwitch && widget.onChanged != null,
        ),
      ),
    );
    await tester.pump();
    expect(
      RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
      SystemMouseCursors.click,
    );

    await gesture.moveTo(
      tester.getCenter(
        find.byWidgetPredicate(
          (widget) => widget is YaruSwitch && widget.onChanged == null,
        ),
      ),
    );
    await tester.pump();
    expect(
      RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
      SystemMouseCursors.basic,
    );
  });

  testWidgets(
    'golden images',
    (tester) async {
      final variant = goldenVariant.currentValue!;

      // ensure traditional focus highlight
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;

      await tester.pumpScaffold(
        YaruSwitch(
          autofocus: variant.hasState(WidgetState.focused),
          value: variant.hasState(WidgetState.selected),
          onChanged: variant.hasState(WidgetState.disabled) ? null : (_) {},
          onOffShapes: variant.label.contains('-shapes'),
        ),
        themeMode: variant.themeMode,
        size: const Size(62, 37),
      );
      await tester.pumpAndSettle();

      if (variant.hasState(WidgetState.pressed)) {
        await tester.down(find.byType(YaruSwitch));
        await tester.pumpAndSettle();
      } else if (variant.hasState(WidgetState.hovered)) {
        await tester.hover(find.byType(YaruSwitch));
        await tester.pumpAndSettle();
      }

      await expectLater(
        find.byType(YaruSwitch),
        matchesGoldenFile('goldens/yaru_switch-${variant.label}.png'),
      );
    },
    variant: goldenVariant,
    tags: 'golden',
  );
}

List<YaruGoldenVariant<T>> switchGoldenThemeVariants<T>(
  String label,
  T widgetStates,
) {
  return [
    ...goldenThemeVariants(label, widgetStates),
    ...goldenThemeVariants(label + '-shapes', widgetStates),
  ];
}

final goldenVariant = ValueVariant({
  ...switchGoldenThemeVariants('unchecked', <WidgetState>{}),
  ...switchGoldenThemeVariants('unckecked-disabled', {WidgetState.disabled}),
  ...switchGoldenThemeVariants('unckecked-focused', {WidgetState.focused}),
  ...switchGoldenThemeVariants('unckecked-hovered', {WidgetState.hovered}),
  ...switchGoldenThemeVariants('unckecked-pressed', {WidgetState.pressed}),
  ...switchGoldenThemeVariants('checked', {WidgetState.selected}),
  ...switchGoldenThemeVariants('checked-disabled', {
    WidgetState.selected,
    WidgetState.disabled,
  }),
  ...switchGoldenThemeVariants('checked-focused', {
    WidgetState.selected,
    WidgetState.focused,
  }),
  ...switchGoldenThemeVariants('checked-hovered', {
    WidgetState.selected,
    WidgetState.hovered,
  }),
  ...switchGoldenThemeVariants('checked-pressed', {
    WidgetState.selected,
    WidgetState.pressed,
  }),
});

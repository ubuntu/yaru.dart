import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yaru/yaru.dart';

import '../yaru_golden_tester.dart';

final _field = find.byType(TextField);

String _text(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).controller.text;

Future<void> _appendCharacters(WidgetTester tester, String characters) async {
  for (final character in characters.split('')) {
    final text = '${_text(tester)}$character';
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      ),
    );
    await tester.pump();
  }
}

List<String> _captureAnnouncements(WidgetTester tester) {
  final announcements = <String>[];
  tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
    SystemChannels.accessibility,
    (notification) async {
      if (notification case {
        'type': 'announce',
        'data': {'message': final String message},
      }) {
        announcements.add(message);
      }
      return null;
    },
  );
  return announcements;
}

enum _GoldenState { focused, disabled, invalid, rtl }

final _goldenVariant = ValueVariant({
  for (final state in _GoldenState.values)
    ...goldenThemeVariants(state.name, state),
});

void main() {
  setUpAll(() async {
    await (FontLoader(
      'packages/yaru/YaruIcons',
    )..addFont(rootBundle.load('assets/yaru_icons.otf'))).load();
    await (FontLoader(
      'Ubuntu',
    )..addFont(rootBundle.load('assets/fonts/Ubuntu-R.ttf'))).load();
  });

  testWidgets(
    'golden images',
    (tester) async {
      addTearDown(tester.view.reset);
      final variant = _goldenVariant.currentValue!;
      final state = variant.value!;
      ThemeData desktop(ThemeData theme) => theme.copyWith(
        platform: TargetPlatform.linux,
        textTheme: theme.textTheme.apply(fontFamily: 'Ubuntu'),
      );
      await tester.pumpScaffold(
        Directionality(
          textDirection: state == _GoldenState.rtl
              ? TextDirection.rtl
              : TextDirection.ltr,
          child: YaruSpinBox(
            value: 42,
            decoration: const InputDecoration(labelText: 'Size'),
            autofocus: state == _GoldenState.focused,
            onChanged: state == _GoldenState.disabled ? null : (_) {},
          ),
        ),
        themeMode: variant.themeMode,
        theme: desktop(yaruLight),
        darkTheme: desktop(yaruDark),
        size: const Size(260, 72),
      );
      if (state == _GoldenState.invalid) {
        await tester.enterText(_field, '101');
      }
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/yaru_spin_box-${variant.label}.png'),
      );
    },
    variant: _goldenVariant,
    tags: 'golden',
  );

  testWidgets('step buttons honor the Yaru icon button theme', (tester) async {
    final theme = yaruLight.copyWith(
      iconButtonTheme: IconButtonThemeData(
        style: yaruLight.iconButtonTheme.style!.copyWith(
          iconColor: const WidgetStatePropertyAll(Colors.purple),
          iconSize: const WidgetStatePropertyAll(26),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
        ),
      ),
    );
    await tester.pumpScaffold(
      SizedBox(width: 240, child: YaruSpinBox(value: 2, onChanged: (_) {})),
      theme: theme,
    );
    for (final icon in [YaruIcons.minus, YaruIcons.plus]) {
      final finder = find.byIcon(icon);
      final iconWidget = tester.widget<Icon>(finder);
      final iconTheme = IconTheme.of(tester.element(finder));
      expect(iconWidget.color ?? iconTheme.color, Colors.purple);
      expect(iconWidget.size ?? iconTheme.size, 26);
    }

    final buttons = tester.widgetList<InkWell>(find.byType(InkWell));
    expect(buttons, hasLength(2));
    expect(
      buttons.map((button) => button.customBorder),
      everyElement(isA<StadiumBorder>()),
    );
  });

  testWidgets('suffix icon constraints leave room for both step buttons', (
    tester,
  ) async {
    final changes = <double>[];
    const suffixKey = ValueKey('custom suffix');
    Future<void> pumpField(double width) => tester.pumpScaffold(
      SizedBox(
        width: width,
        child: YaruSpinBox(
          value: 4,
          decoration: const InputDecoration(
            suffixIcon: SizedBox(key: suffixKey, width: 64, height: 16),
            suffixIconConstraints: BoxConstraints(maxWidth: 48),
          ),
          onChanged: changes.add,
        ),
      ),
    );

    await pumpField(320);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byKey(suffixKey)).width, 48);

    await pumpField(110);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(YaruIcons.minus));
    await tester.pump();
    await tester.tap(find.byIcon(YaruIcons.plus));
    await tester.pump();
    expect(changes, [3, 4]);
  });

  testWidgets('a step button click changes the value once and keeps focus', (
    tester,
  ) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    final changes = <double>[];
    await tester.pumpScaffold(
      SizedBox(
        width: 240,
        child: YaruSpinBox(
          value: 2,
          focusNode: focusNode,
          onChanged: changes.add,
        ),
      ),
    );

    await tester.tap(_field);
    await tester.pump();
    await tester.tap(find.byIcon(YaruIcons.plus));
    await tester.pump();

    expect(changes, [3]);
    expect(_text(tester), '3');
    expect(focusNode.hasFocus, isTrue);
  });

  testWidgets('steps once when press and release arrive in one batch', (
    tester,
  ) async {
    final changes = <double>[];
    await tester.pumpScaffold(
      SizedBox(
        width: 240,
        child: YaruSpinBox(value: 2, onChanged: changes.add),
      ),
    );

    // The engine delivers a pointer packet synchronously, so a quick tap's up
    // can be handled before microtasks queued by its down.
    final location = tester.getCenter(find.byIcon(YaruIcons.plus));
    const pointer = 2000;
    tester.binding
      ..handlePointerEvent(
        PointerDownEvent(
          viewId: tester.view.viewId,
          pointer: pointer,
          position: location,
        ),
      )
      ..handlePointerEvent(
        PointerUpEvent(
          viewId: tester.view.viewId,
          pointer: pointer,
          position: location,
        ),
      );
    await tester.pump();

    expect(changes, [3]);
    expect(_text(tester), '3');
  });

  testWidgets('repeats a press batched with an earlier tap', (tester) async {
    final changes = <double>[];
    await tester.pumpScaffold(
      SizedBox(
        width: 240,
        child: YaruSpinBox(value: 2, onChanged: changes.add),
      ),
    );

    final location = tester.getCenter(find.byIcon(YaruIcons.plus));
    final tap = TestPointer(2000);
    final hold = TestPointer(2001);
    tester.binding
      ..handlePointerEvent(tap.down(location))
      ..handlePointerEvent(tap.up())
      ..handlePointerEvent(hold.down(location));
    await tester.pump();
    expect(changes, [3, 4]);

    await tester.pump(const Duration(milliseconds: 500));
    tester.binding.handlePointerEvent(hold.up());
    await tester.pump();
    expect(changes, [3, 4, 5]);
  });

  testWidgets('types a draft and steps from it within the configured range', (
    tester,
  ) async {
    final changes = <double>[];
    await tester.pumpScaffold(
      SizedBox(
        width: 240,
        child: YaruSpinBox(
          value: 4,
          min: 2,
          max: 8,
          step: 2,
          onChanged: changes.add,
        ),
      ),
    );

    await tester.enterText(_field, '5');
    expect(changes, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);

    expect(changes, [7, 8, 6, 4, 2]);
    expect(_text(tester), '2');
  });

  testWidgets('does not turn a typed decimal into a different integer', (
    tester,
  ) async {
    final changes = <double>[];
    await tester.pumpScaffold(
      SizedBox(
        width: 320,
        child: YaruSpinBox(
          value: 16,
          min: 16,
          max: 512,
          onChanged: changes.add,
        ),
      ),
    );

    await tester.enterText(_field, '32');
    await _appendCharacters(tester, '.5');
    expect(_text(tester), '32.5');
    expect(
      tester.widget<TextField>(_field).decoration!.errorText,
      'Enter a whole number',
    );

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(changes, isEmpty);
    expect(_text(tester), '16');
  });

  testWidgets('commits a decimal typed with the locale separator', (
    tester,
  ) async {
    final changes = <double>[];
    const locale = Locale('de');
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        supportedLocales: const [locale],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: YaruSpinBox(
            value: 2,
            step: 0.1,
            decimals: 1,
            onChanged: changes.add,
          ),
        ),
      ),
    );

    expect(_text(tester), '2,0');
    await tester.enterText(_field, '1');
    await _appendCharacters(tester, ',5');
    expect(_text(tester), '1,5');
    await tester.testTextInput.receiveAction(TextInputAction.done);

    expect(changes, [1.5]);
    expect(_text(tester), '1,5');
  });

  testWidgets('keeps the decimal draft and caret when the locale changes', (
    tester,
  ) async {
    final changes = <double>[];
    Future<void> pump(Locale locale) => tester.pumpWidget(
      MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('de'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: YaruSpinBox(
            value: 2,
            step: 0.1,
            decimals: 1,
            onChanged: changes.add,
          ),
        ),
      ),
    );

    await pump(const Locale('en'));
    await tester.enterText(_field, '1.5');
    const selection = TextSelection.collapsed(offset: 1);
    final controller = tester
        .widget<EditableText>(find.byType(EditableText))
        .controller;
    controller.selection = selection;

    await pump(const Locale('de'));
    expect(_text(tester), '1,5');
    expect(controller.selection, selection);
    expect(changes, isEmpty);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    expect(changes, [1.6]);
    expect(_text(tester), '1,6');
  });

  testWidgets('shows and accepts the locale digits and ASCII digits', (
    tester,
  ) async {
    final changes = <double>[];
    const locale = Locale('fa');
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        supportedLocales: const [locale],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: YaruSpinBox(
            value: 2,
            step: 0.1,
            decimals: 1,
            onChanged: changes.add,
          ),
        ),
      ),
    );

    expect(_text(tester), '۲٫۰');
    await tester.enterText(_field, '۱');
    await _appendCharacters(tester, '٫۵');
    expect(_text(tester), '۱٫۵');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(changes, [1.5]);
    expect(_text(tester), '۱٫۵');

    await tester.enterText(_field, '3.5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(changes, [1.5, 3.5]);
    expect(_text(tester), '۳٫۵');
  });

  testWidgets('clamps a typed negative draft to a non-negative minimum', (
    tester,
  ) async {
    final changes = <double>[];
    await tester.pumpScaffold(
      SizedBox(
        width: 320,
        child: YaruSpinBox(value: 4, onChanged: changes.add),
      ),
    );

    await tester.enterText(_field, '');
    await _appendCharacters(tester, '-5');
    expect(_text(tester), '-5');
    expect(
      tester.widget<TextField>(_field).decoration!.errorText,
      'Enter a value between 0 and 100',
    );

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(changes, [0]);
    expect(_text(tester), '0');
  });

  testWidgets('rejects a precision that a double cannot report', (
    tester,
  ) async {
    await tester.pumpScaffold(
      YaruSpinBox(
        value: 1,
        max: 2,
        step: 1e-20,
        decimals: 20,
        onChanged: (_) {},
      ),
    );
    expect(tester.takeException(), isAssertionError);
  });

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    final increase = kind == PointerDeviceKind.mouse;
    testWidgets('holds a step button with $kind and stops at the limit', (
      tester,
    ) async {
      final changes = <double>[];
      final steps = increase ? [3, 4, 5] : [2, 1, 0];
      await tester.pumpScaffold(
        SizedBox(
          width: 240,
          child: YaruSpinBox(
            value: increase ? 2 : 3,
            max: 5,
            onChanged: changes.add,
          ),
        ),
      );
      await tester.tap(_field);
      await tester.pump();

      final gesture = await tester.startGesture(
        tester.getCenter(
          find.byIcon(increase ? YaruIcons.plus : YaruIcons.minus),
        ),
        kind: kind,
      );
      expect(changes, steps.take(1));
      await tester.pump(const Duration(milliseconds: 499));
      expect(changes, steps.take(1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(changes, steps.take(2));
      await tester.pump(const Duration(milliseconds: 50));
      expect(changes, steps);
      await tester.pump(const Duration(milliseconds: 500));
      await gesture.up();
      expect(changes, steps);

      await tester.sendKeyEvent(
        increase ? LogicalKeyboardKey.arrowDown : LogicalKeyboardKey.arrowUp,
      );
      expect(changes, [...steps, increase ? 4 : 1]);
    });
  }

  testWidgets('a hold repeats anywhere on a themed button and stops off it', (
    tester,
  ) async {
    final theme = yaruLight.copyWith(
      iconButtonTheme: IconButtonThemeData(
        style: yaruLight.iconButtonTheme.style!.copyWith(
          minimumSize: const WidgetStatePropertyAll(Size.square(48)),
          maximumSize: const WidgetStatePropertyAll(Size.square(48)),
        ),
      ),
    );
    final changes = <double>[];
    await tester.pumpScaffold(
      SizedBox(
        width: 240,
        child: YaruSpinBox(value: 2, max: 100, onChanged: changes.add),
      ),
      theme: theme,
    );

    final plus = find.byIcon(YaruIcons.plus);
    final gesture = await tester.startGesture(tester.getCenter(plus));
    await tester.pump();
    expect(changes, [3]);

    await gesture.moveBy(const Offset(20, 0));
    await tester.pump(const Duration(milliseconds: 500));
    expect(changes, [3, 4]);

    await gesture.moveBy(const Offset(40, 0));
    await tester.pump(const Duration(milliseconds: 500));
    await gesture.up();
    expect(changes, [3, 4]);
  });

  testWidgets('exposes an editable value and two named, actionable buttons', (
    tester,
  ) async {
    final changes = <double>[];
    await tester.pumpScaffold(
      SizedBox(
        width: 240,
        child: YaruSpinBox(
          value: 3,
          min: 2,
          max: 4,
          decoration: const InputDecoration(labelText: 'Size'),
          increaseSemanticLabel: 'Increase size',
          onChanged: changes.add,
        ),
      ),
    );

    final field = find.semantics.byLabel('Size');
    final increase = find.semantics.byLabel('Increase size');
    final decrease = find.semantics.byLabel('Decrease');
    expect(field, findsOne);
    final fieldData = field.evaluate().single.getSemanticsData();
    expect(fieldData.flagsCollection.isTextField, isTrue);
    expect(fieldData.value, '3');
    expect(fieldData.minValue, '2');
    expect(fieldData.maxValue, '4');
    expect(fieldData.hasAction(SemanticsAction.increase), isTrue);
    expect(fieldData.hasAction(SemanticsAction.decrease), isTrue);
    for (final button in [increase, decrease]) {
      final data = button.evaluate().single.getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
    }

    tester.semantics.performAction(field, SemanticsAction.increase);
    await tester.pump();
    expect(changes, [4]);
    expect(
      field.evaluate().single.getSemanticsData().hasAction(
        SemanticsAction.increase,
      ),
      isFalse,
    );
    expect(
      increase.evaluate().single.getSemanticsData().hasAction(
        SemanticsAction.tap,
      ),
      isFalse,
    );

    tester.semantics.performAction(decrease, SemanticsAction.tap);
    await tester.pump();
    expect(changes, [4, 3]);
  });

  testWidgets('supports page and limit shortcuts without taking Home and End', (
    tester,
  ) async {
    final changes = <double>[];
    await tester.pumpScaffold(
      SizedBox(
        width: 240,
        child: YaruSpinBox(
          value: 40,
          min: 4,
          max: 80,
          step: 2,
          onChanged: changes.add,
        ),
      ),
    );
    await tester.tap(_field);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    final controller = tester.widget<TextField>(_field).controller!;
    expect(controller.selection.baseOffset, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    expect(controller.selection.baseOffset, 2);
    expect(changes, isEmpty);

    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.pageDown);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.pageDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.pageDown);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);

    expect(changes, [60, 40, 20, 80, 4, 80, 4]);
  });

  testWidgets('claims wheel events only while the field is focused', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final changes = <double>[];
    await tester.pumpScaffold(
      SizedBox(
        height: 300,
        child: ListView(
          controller: controller,
          children: [
            const SizedBox(height: 100),
            Center(
              child: SizedBox(
                width: 240,
                child: YaruSpinBox(value: 3, onChanged: changes.add),
              ),
            ),
            const SizedBox(height: 1000),
          ],
        ),
      ),
    );

    Future<void> scrollDown() async {
      await tester.sendEventToBinding(
        PointerScrollEvent(
          viewId: tester.view.viewId,
          kind: PointerDeviceKind.mouse,
          position: tester.getCenter(_field),
          scrollDelta: const Offset(0, 40),
        ),
      );
      await tester.pumpAndSettle();
    }

    await scrollDown();
    expect(controller.offset, 40);
    expect(changes, isEmpty);

    await tester.tap(_field);
    await tester.pump();
    await scrollDown();
    expect(changes, [2]);
    expect(controller.offset, 40);
  });

  testWidgets('commits or reverts drafts and steps on the displayed range', (
    tester,
  ) async {
    final changes = <double>[];
    await tester.pumpScaffold(
      SizedBox(
        width: 240,
        child: YaruSpinBox(
          value: 0,
          min: -0.45,
          max: 0.35,
          step: 0.1,
          pageStep: 0.2,
          decimals: 1,
          onChanged: changes.add,
        ),
      ),
    );

    await tester.enterText(_field, '0.9');
    await tester.pump();
    expect(_text(tester), '0.9');
    final data = find.semantics
        .byValue('0.9')
        .evaluate()
        .single
        .getSemanticsData();
    expect(data.validationResult, SemanticsValidationResult.invalid);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(changes, [0.3]);
    expect(_text(tester), '0.3');

    await tester.enterText(_field, '-');
    await tester.tapAt(const Offset(10, 10), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(_text(tester), '0.3');

    await tester.tap(_field);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    for (var i = 0; i < 6; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    }
    expect(changes, [0.3, 0.1, 0, -0.1, -0.2, -0.3, -0.4]);
    expect(_text(tester), '-0.4');
  });

  testWidgets('keeps the caret on a parent echo, but honors new bounds', (
    tester,
  ) async {
    var value = 18.1;
    var max = 100.0;
    late StateSetter rebuild;
    final changes = <double>[];
    await tester.pumpScaffold(
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return SizedBox(
            width: 240,
            child: YaruSpinBox(
              value: value,
              max: max,
              onChanged: (next) {
                changes.add(next);
                setState(() => value = next);
              },
            ),
          );
        },
      ),
    );

    await tester.enterText(_field, '29');
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    rebuild(() {});
    await tester.pump();
    expect(_text(tester), '29');
    expect(
      tester.widget<TextField>(_field).controller!.selection.baseOffset,
      0,
    );

    rebuild(() => value = 18.2);
    await tester.pump();
    expect(_text(tester), '18');

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.enterText(_field, '29');
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    expect(_text(tester), '29');
    expect(
      tester.widget<TextField>(_field).controller!.selection.baseOffset,
      0,
    );

    rebuild(() {
      max = 10;
      value = 42;
    });
    await tester.pump();
    expect(_text(tester), '10');
    await tester.tapAt(const Offset(10, 10), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(changes, [19]);
  });

  testWidgets('marks fractional input just above the maximum as invalid', (
    tester,
  ) async {
    await tester.pumpScaffold(
      SizedBox(
        width: 400,
        child: YaruSpinBox(
          value: 1,
          max: 1,
          step: 0.1,
          decimals: 14,
          onChanged: (_) {},
        ),
      ),
    );
    const draft = '1.00000000000001';
    await tester.enterText(_field, draft);
    await tester.pump();
    final data = find.semantics
        .byValue(draft)
        .evaluate()
        .single
        .getSemanticsData();
    expect(data.validationResult, SemanticsValidationResult.invalid);
  });

  testWidgets('explains why a draft is invalid', (tester) async {
    String? errorText() =>
        tester.widget<TextField>(_field).decoration!.errorText;
    await tester.pumpScaffold(
      SizedBox(
        width: 400,
        child: YaruSpinBox(value: 4, min: -2, max: 8, onChanged: (_) {}),
      ),
    );

    await tester.enterText(_field, '9');
    await tester.pump();
    expect(errorText(), 'Enter a value between -2 and 8');

    await tester.enterText(_field, '-');
    await tester.pump();
    expect(errorText(), 'Enter a whole number');

    await tester.enterText(_field, '5');
    await tester.pump();
    expect(errorText(), isNull);
  });

  testWidgets('uses supplied error messages with localized bounds', (
    tester,
  ) async {
    const locale = Locale('de');
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        supportedLocales: const [locale],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: SizedBox(
            width: 400,
            child: YaruSpinBox(
              value: 1,
              max: 2,
              step: 0.5,
              decimals: 1,
              formatErrorText: 'Zahl eingeben',
              rangeErrorTextBuilder: (min, max) => 'Von $min bis $max',
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    String? errorText() =>
        tester.widget<TextField>(_field).decoration!.errorText;

    await tester.enterText(_field, '3');
    await tester.pump();
    expect(errorText(), 'Von 0,0 bis 2,0');

    await tester.enterText(_field, ',');
    await tester.pump();
    expect(errorText(), 'Zahl eingeben');
  });

  testWidgets('debounces invalid draft announcements', (tester) async {
    final announcements = _captureAnnouncements(tester);
    await tester.pumpScaffold(
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(supportsAnnounce: true),
          child: SizedBox(
            width: 400,
            child: YaruSpinBox(value: 4, min: 2, max: 8, onChanged: (_) {}),
          ),
        ),
      ),
    );

    await tester.enterText(_field, '9');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 699));
    expect(announcements, isEmpty);

    await tester.pump(const Duration(milliseconds: 1));
    expect(announcements, ['Enter a value between 2 and 8']);
  });

  testWidgets('announces the correction when submitted before the error', (
    tester,
  ) async {
    final announcements = _captureAnnouncements(tester);
    final changes = <double>[];
    await tester.pumpScaffold(
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(supportsAnnounce: true),
          child: SizedBox(
            width: 400,
            child: YaruSpinBox(
              value: 4,
              min: 2,
              max: 8,
              onChanged: changes.add,
            ),
          ),
        ),
      ),
    );

    await tester.enterText(_field, '9');
    await tester.pump(const Duration(milliseconds: 100));
    expect(announcements, isEmpty);

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(changes, [8]);
    expect(announcements, ['8']);

    await tester.pump(const Duration(seconds: 1));
    expect(announcements, ['8']);
  });

  testWidgets('cancels the invalid draft announcement when corrected', (
    tester,
  ) async {
    final announcements = _captureAnnouncements(tester);
    await tester.pumpScaffold(
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(supportsAnnounce: true),
          child: SizedBox(
            width: 400,
            child: YaruSpinBox(value: 4, min: 2, max: 8, onChanged: (_) {}),
          ),
        ),
      ),
    );

    await tester.enterText(_field, '9');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(_field, '5');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(announcements, isEmpty);
  });

  testWidgets('Tab skips the step buttons and interactive decoration', (
    tester,
  ) async {
    final fieldFocus = FocusNode();
    final nextFocus = FocusNode();
    addTearDown(fieldFocus.dispose);
    addTearDown(nextFocus.dispose);
    await tester.pumpScaffold(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 240,
            child: YaruSpinBox(
              value: 2,
              onChanged: (_) {},
              focusNode: fieldFocus,
              decoration: InputDecoration(
                suffixIcon: IconButton(
                  icon: const Icon(YaruIcons.information),
                  onPressed: () {},
                ),
              ),
            ),
          ),
          TextButton(
            focusNode: nextFocus,
            onPressed: () {},
            child: const Text('Next'),
          ),
        ],
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(fieldFocus.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(nextFocus.hasFocus, isTrue);
  });

  testWidgets('cancel and rebuild stop a hold before its next step', (
    tester,
  ) async {
    final changes = <double>[];
    var enabled = true;
    late StateSetter rebuild;
    await tester.pumpScaffold(
      StatefulBuilder(
        builder: (context, setState) {
          rebuild = setState;
          return SizedBox(
            width: 240,
            child: YaruSpinBox(
              value: 10,
              onChanged: enabled ? changes.add : null,
            ),
          );
        },
      ),
    );

    final minus = find.byIcon(YaruIcons.minus);
    final first = await tester.startGesture(tester.getCenter(minus));
    await first.cancel();
    await tester.pump(const Duration(milliseconds: 600));
    expect(changes, [9]);

    final location = tester.getCenter(minus);
    // Stay clear of the pointer IDs that the tester assigns automatically.
    const mousePointer = 1000;
    final mouse = await tester.createGesture(
      pointer: mousePointer,
      kind: PointerDeviceKind.mouse,
    );
    await mouse.down(location);
    await mouse.updateWithCustomEvent(
      PointerMoveEvent(
        viewId: tester.view.viewId,
        pointer: mousePointer,
        position: location,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryButton,
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await mouse.up();
    expect(changes, [9, 8]);

    final second = await tester.startGesture(tester.getCenter(minus));
    rebuild(() => enabled = false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await second.up();
    expect(changes, [9, 8, 7]);
    expect(_text(tester), '10');

    rebuild(() => enabled = true);
    await tester.pump();
    final last = await tester.startGesture(tester.getCenter(minus));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
    await last.up();
    expect(changes, [9, 8, 7, 9]);
  });

  testWidgets(
    'announces the accepted keyboard step on Linux only',
    (tester) async {
      final announcements = _captureAnnouncements(tester);
      final isLinux = defaultTargetPlatform == TargetPlatform.linux;
      var value = 2.0;
      await tester.pumpScaffold(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(supportsAnnounce: true),
            child: StatefulBuilder(
              builder: (context, setState) => YaruSpinBox(
                value: value,
                max: 4,
                onChanged: (next) =>
                    setState(() => value = next == 3 ? 4 : next),
              ),
            ),
          ),
        ),
      );

      await tester.tap(_field);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(_text(tester), '4');
      expect(announcements, isLinux ? ['4'] : isEmpty);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(announcements, isLinux ? ['4'] : isEmpty);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.linux,
      TargetPlatform.macOS,
    }),
  );

  testWidgets(
    'announces a keyboard step back to the committed value on Linux',
    (tester) async {
      final announcements = _captureAnnouncements(tester);
      final changes = <double>[];
      await tester.pumpScaffold(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(supportsAnnounce: true),
            child: YaruSpinBox(value: 4, max: 8, onChanged: changes.add),
          ),
        ),
      );

      await tester.tap(_field);
      await tester.enterText(_field, '5');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(_text(tester), '4');
      expect(changes, isEmpty);
      expect(
        announcements,
        defaultTargetPlatform == TargetPlatform.linux ? ['4'] : isEmpty,
      );
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.linux,
      TargetPlatform.macOS,
    }),
  );

  testWidgets('announces the accepted button value only when unfocused', (
    tester,
  ) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    final announcements = _captureAnnouncements(tester);

    var value = 2.0;
    await tester.pumpScaffold(
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(supportsAnnounce: true),
          child: StatefulBuilder(
            builder: (context, setState) => SizedBox(
              width: 240,
              child: YaruSpinBox(
                value: value,
                focusNode: focusNode,
                onChanged: (next) =>
                    setState(() => value = next == 3 ? 4 : next),
              ),
            ),
          ),
        ),
      ),
    );

    final plus = find.byIcon(YaruIcons.plus);
    tester.semantics.performAction(
      find.semantics.byLabel('Increase'),
      SemanticsAction.tap,
    );
    await tester.pump();
    expect(_text(tester), '4');
    expect(announcements, ['4']);

    await tester.tap(_field);
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);
    await tester.tap(plus);
    await tester.pump();
    expect(_text(tester), '5');
    expect(announcements, ['4']);

    focusNode.unfocus();
    await tester.pump();
    expect(focusNode.hasFocus, isFalse);
    await tester.tap(plus);
    await tester.tap(plus);
    await tester.pump();
    expect(_text(tester), '7');
    expect(announcements, ['4', '7']);
  });
}

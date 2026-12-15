import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yaru/yaru.dart';

import '../yaru_golden_tester.dart';

void main() {
  testWidgets('the checkbox react to taps', (tester) async {
    var clicked = false;

    Widget builder() {
      return MaterialApp(
        home: Scaffold(
          body: YaruWindowControl(
            type: YaruWindowControlType.minimize,
            onTap: () {
              clicked = true;
            },
          ),
        ),
      );
    }

    final checkboxFinder = find.byType(YaruWindowControl);

    await tester.pumpWidget(builder());
    await tester.tap(checkboxFinder);
    expect(clicked, isTrue);
  });

  testWidgets('close exposes a default accessible name', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpScaffold(
      YaruWindowControl(type: YaruWindowControlType.close, onTap: () {}),
    );

    expect(
      tester.getSemantics(find.byType(YaruWindowControl)),
      matchesSemantics(
        label: 'Close',
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('builds without material localizations', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Theme(
          data: ThemeData(),
          child: YaruWindowControl(
            type: YaruWindowControlType.close,
            onTap: () {},
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('uses the custom semantic label', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpScaffold(
      YaruWindowControl(
        type: YaruWindowControlType.close,
        semanticLabel: 'Dismiss',
        onTap: () {},
      ),
    );

    expect(find.bySemanticsLabel('Dismiss'), findsOneWidget);
    expect(find.bySemanticsLabel('Close'), findsNothing);
    handle.dispose();
  });

  testWidgets('is not part of the focus order by default', (tester) async {
    var taps = 0;
    await tester.pumpScaffold(
      YaruWindowControl(
        type: YaruWindowControlType.minimize,
        onTap: () => taps++,
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(taps, 0);
  });

  testWidgets('focusable can be reached with Tab and activated with Enter and '
      'Space', (tester) async {
    var taps = 0;
    await tester.pumpScaffold(
      YaruWindowControl(
        type: YaruWindowControlType.minimize,
        focusable: true,
        onTap: () => taps++,
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(taps, 2);
  });

  testWidgets('is skipped by Tab when disabled', (tester) async {
    await tester.pumpScaffold(
      const YaruWindowControl(
        type: YaruWindowControlType.close,
        focusable: true,
        onTap: null,
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>());
  });

  testWidgets(
    'golden images',
    (tester) async {
      final variant = goldenVariant.currentValue!;

      late YaruWindowControlType type;

      if (variant.label.contains('close')) {
        type = YaruWindowControlType.close;
      } else if (variant.label.contains('maximize')) {
        type = YaruWindowControlType.maximize;
      } else if (variant.label.contains('restore')) {
        type = YaruWindowControlType.restore;
      } else if (variant.label.contains('minimize')) {
        type = YaruWindowControlType.minimize;
      }

      late YaruWindowControlPlatform platform;
      late Size size;

      if (variant.label.startsWith('windows')) {
        platform = YaruWindowControlPlatform.windows;
        size = const Size.square(kYaruWindowsWindowControlSize);
      } else {
        platform = YaruWindowControlPlatform.yaru;
        size = const Size.square(kYaruWindowControlSize);
      }

      await tester.pumpScaffold(
        YaruWindowControl(
          type: type,
          platform: platform,
          onTap: variant.hasState(WidgetState.disabled) ? null : () {},
        ),
        themeMode: variant.themeMode,
        size: size,
      );
      await tester.pumpAndSettle();

      if (variant.hasState(WidgetState.pressed)) {
        await tester.down(find.byType(YaruWindowControl));
        await tester.pumpAndSettle();
      } else if (variant.hasState(WidgetState.hovered)) {
        await tester.hover(find.byType(YaruWindowControl));
        await tester.pumpAndSettle();
      }

      await expectLater(
        find.byType(YaruWindowControl),
        matchesGoldenFile('goldens/yaru_window_control-${variant.label}.png'),
      );
    },
    variant: goldenVariant,
    tags: 'golden',
  );
}

final goldenVariant = ValueVariant({
  for (final platform in YaruWindowControlPlatform.values)
    for (final type in YaruWindowControlType.values)
      ...() {
        final platformPrefix = platform == YaruWindowControlPlatform.windows
            ? 'windows-'
            : '';
        return {
          ...goldenThemeVariants(
            '$platformPrefix${type.name}',
            <WidgetState>{},
          ),
          ...goldenThemeVariants('$platformPrefix${type.name}-disabled', {
            WidgetState.disabled,
          }),
          ...goldenThemeVariants('$platformPrefix${type.name}-hovered', {
            WidgetState.hovered,
          }),
          ...goldenThemeVariants('$platformPrefix${type.name}-pressed', {
            WidgetState.pressed,
          }),
        };
      }(),
});

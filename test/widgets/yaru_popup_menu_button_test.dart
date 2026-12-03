import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yaru/yaru.dart';

import '../yaru_golden_tester.dart';

void main() {
  testWidgets(
    'golden images',
    (tester) async {
      final variant = goldenVariant.currentValue!;

      await tester.pumpScaffold(
        YaruPopupMenuButton<dynamic>(
          itemBuilder: (context) => [],
          enabled: !variant.hasState(WidgetState.disabled),
          child: const Text('Menu'),
        ),
        themeMode: variant.themeMode,
        size: const Size(104, 48),
      );
      await tester.pumpAndSettle();

      if (variant.hasState(WidgetState.pressed)) {
        await tester.down(find.byType(YaruPopupMenuButton));
        await tester.pump(const Duration(milliseconds: 200));
      } else if (variant.hasState(WidgetState.hovered)) {
        await tester.hover(find.byType(YaruPopupMenuButton));
        await tester.pumpAndSettle();
      }

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(
          'goldens/yaru_popup_menu_button-${variant.label}.png',
        ),
      );
    },
    variant: goldenVariant,
    tags: 'golden',
  );

  testWidgets('preserves font', (tester) async {
    await tester.pumpScaffold(
      YaruPopupMenuButton(
        itemBuilder: (context) => [],
        child: const Text('Menu'),
      ),
      themeMode: ThemeMode.light,
      theme: yaruLight.copyWith(
        textTheme: const TextTheme(
          bodyMedium: TextStyle(fontFamily: 'MyCustomFont'),
        ),
      ),
      size: const Size(104, 48),
    );

    final textContext = tester.element(find.text('Menu'));
    final textStyle = DefaultTextStyle.of(textContext).style;
    expect(
      textStyle.fontWeight,
      FontWeight.w500,
      reason: 'Should apply YaruPopupMenuButton styles',
    );
    expect(
      textStyle.fontFamily,
      'MyCustomFont',
      reason: 'Should preserve parent styles',
    );
  });

  testWidgets('fades children with their own colour when disabled', (
    tester,
  ) async {
    await tester.pumpScaffold(
      YaruPopupMenuButton(
        itemBuilder: (context) => [],
        enabled: false,
        child: const Text('Menu', style: TextStyle(color: Colors.red)),
      ),
      themeMode: ThemeMode.light,
      size: const Size(104, 48),
    );

    final opacity = tester.widget<Opacity>(
      find.ancestor(of: find.text('Menu'), matching: find.byType(Opacity)),
    );
    expect(
      opacity.opacity,
      Theme.of(tester.element(find.text('Menu'))).disabledColor.a,
    );
  });
}

final goldenVariant = ValueVariant({
  ...goldenThemeVariants('normal', <WidgetState>{}),
  ...goldenThemeVariants('disabled', {WidgetState.disabled}),
  ...goldenThemeVariants('hovered', {WidgetState.hovered}),
});

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yaru/yaru.dart';

import '../yaru_golden_tester.dart';

void main() {
  testWidgets('exposes an accessible name', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpScaffold(const YaruBackButton());

    expect(
      tester.getSemantics(find.byType(YaruBackButton)),
      matchesSemantics(
        label: 'Back',
        tooltip: 'Back',
        isButton: true,
        isEnabled: true,
        isFocusable: true,
        hasEnabledState: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('uses the custom semantic label', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpScaffold(
      const YaruBackButton(icon: Icon(Icons.close), semanticLabel: 'Return'),
    );

    expect(find.bySemanticsLabel('Return'), findsOneWidget);
    expect(find.bySemanticsLabel('Back'), findsNothing);
    handle.dispose();
  });

  testWidgets(
    'golden images',
    (tester) async {
      final variant = goldenVariant.currentValue!;

      await tester.pumpScaffold(
        const YaruBackButton(),
        themeMode: variant.themeMode,
        size: const Size(40, 40),
      );
      await tester.pumpAndSettle();

      if (variant.hasState(WidgetState.pressed)) {
        await tester.down(find.byType(YaruBackButton));
        await tester.pumpAndSettle();
      } else if (variant.hasState(WidgetState.hovered)) {
        await tester.hover(find.byType(YaruBackButton));
        await tester.pumpAndSettle();
      }

      await expectLater(
        find.byType(YaruBackButton),
        matchesGoldenFile('goldens/yaru_back_button-${variant.label}.png'),
      );
    },
    variant: goldenVariant,
    tags: 'golden',
  );
}

final goldenVariant = ValueVariant({
  ...goldenThemeVariants('normal', <WidgetState>{}),
  ...goldenThemeVariants('hovered', {WidgetState.hovered}),
  ...goldenThemeVariants('pressed', {WidgetState.pressed}),
});

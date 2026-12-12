import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:watch_it/watch_it.dart';
import 'package:yaru/yaru.dart';
import 'package:yaru_example/example.dart';
import 'package:yaru_example/example_home.dart';
import 'package:yaru_example/example_model.dart';

void main() {
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('high contrast preserves ${mode.name} mode', (tester) async {
      final model = ExampleModel(Connectivity())..setThemeMode(mode);
      di.registerSingleton<ExampleModel>(model);
      addTearDown(() async {
        await di.unregister<ExampleModel>();
        model.dispose();
      });
      final dispatcher = tester.platformDispatcher;
      addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(highContrast: true);

      await tester.pumpWidget(const ExampleHome());

      final theme = Theme.of(tester.element(find.byType(Example)));
      final expected = mode == ThemeMode.light
          ? yaruHighContrastLight
          : yaruHighContrastDark;
      expect(theme.colorScheme, expected.colorScheme);
    });
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:yaru/icons.dart';

import 'yaru_back_button_theme.dart';
import 'yaru_icon_button.dart';

/// A Yaru style back button.
class YaruBackButton extends StatelessWidget {
  /// Creates a [YaruBackButton].
  const YaruBackButton({
    super.key,
    this.onPressed,
    this.style,
    this.icon,
    this.semanticLabel,
  });

  /// An optional callback that is called when the button is pressed.
  ///
  /// By default, [Navigator.maybePop] is called.
  final VoidCallback? onPressed;

  /// The style of the button. Overrides [YaruBackButtonThemeData.style] and
  /// defaults to [YaruBackButtonStyle.square].
  final YaruBackButtonStyle? style;

  /// Optional icon used inside the [YaruIconButton]
  /// Defaults to `const Icon(YaruIcons.go_previous)`
  final Widget? icon;

  /// Optional accessible name of the button.
  ///
  /// Defaults to [MaterialLocalizations.backButtonTooltip]. It replaces any
  /// semantics of [icon].
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = YaruBackButtonTheme.of(context);
    final round = (style ?? theme?.style) == YaruBackButtonStyle.rounded;
    final shape = round ? const CircleBorder() : const BeveledRectangleBorder();
    final tooltip = MaterialLocalizations.of(context).backButtonTooltip;
    return YaruIconButton(
      // The Linux embedder does not expose tooltips as names, so the label is
      // set explicitly. See https://github.com/flutter/flutter/issues/196369
      icon: Semantics(
        label: semanticLabel ?? tooltip,
        excludeSemantics: true,
        child: icon ?? const Icon(YaruIcons.go_previous),
      ),
      tooltip: tooltip,
      style: ButtonStyle(shape: ButtonStyleButton.allOrNull(shape)),
      onPressed: () {
        if (onPressed != null) {
          onPressed!();
        } else {
          Navigator.maybePop(context);
        }
      },
    );
  }
}

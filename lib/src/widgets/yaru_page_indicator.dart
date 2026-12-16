import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'yaru_carousel.dart';
import 'yaru_page_indicator_layout_delegate.dart';
import 'yaru_page_indicator_theme.dart';

typedef YaruPageIndicatorItemBuilder<T> = T Function(
  int index,
  int selectedIndex,
  int length,
);

typedef YaruPageIndicatorTextBuilder = Widget Function(int page, int length);

/// Returns the accessible name of a page. [page] is 1-based, like the one
/// passed to [YaruPageIndicatorTextBuilder].
typedef YaruPageIndicatorSemanticLabelBuilder = String Function(
  BuildContext context,
  int page,
  int length,
);

String _defaultSemanticLabel(BuildContext context, int page, int length) {
  final localizations = MaterialLocalizations.of(context);
  return 'Page ${localizations.formatDecimal(page)} '
      'of ${localizations.formatDecimal(length)}';
}

enum _FocusMove { previous, next, first, last }

class _FocusMoveIntent extends Intent {
  const _FocusMoveIntent(this.move);

  final _FocusMove move;
}

/// A responsive page indicator.
///
/// If there's enough space, it will be rendered into a line of dots,
/// if not, it will be rendered into a text-based indicator.
///
/// When [onTap] is set, the dots are exposed to assistive technologies as a
/// tab bar of tabs named by [semanticLabelBuilder], with the current page
/// marked as selected. The dots form a single tab stop that lands on the
/// current page.
/// Left and Right arrows move focus between dots (mirrored in right-to-left
/// layouts), Home and End move to the first and last dot, and Enter or Space
/// calls [onTap] for the focused dot.
///
/// The semantics of the widgets returned by [itemBuilder] and [textBuilder]
/// are replaced by the ones described above.
///
/// See also:
///
///  * [YaruCarousel], display a list of widgets in a carousel view.
class YaruPageIndicator extends StatefulWidget {
  /// Create a [YaruPageIndicator].
  YaruPageIndicator({
    super.key,
    required this.length,
    required this.page,
    this.onTap,
    this.mouseCursor,
    this.textBuilder,
    this.textStyle,
    this.semanticLabelBuilder,
    double? dotSize,
    double? dotSpacing,
    this.animationDuration,
    this.animationCurve,
  }) : assert(page >= 0 && page <= length - 1),
       itemBuilder = null {
    itemSizeBuilder = dotSize != null
        ? (_, __, ___) => Size.square(dotSize)
        : null;
    layoutDelegate = dotSpacing != null
        ? YaruPageIndicatorSteppedDelegate(baseItemSpacing: dotSpacing)
        : null;
  }

  /// Create a [YaruPageIndicator].
  // ignore: prefer_const_constructors_in_immutables
  YaruPageIndicator.builder({
    super.key,
    required this.length,
    required this.page,
    this.onTap,
    this.itemSizeBuilder,
    this.itemBuilder,
    this.mouseCursor,
    this.textBuilder,
    this.textStyle,
    this.semanticLabelBuilder,
    this.layoutDelegate,
    this.animationDuration,
    this.animationCurve,
  }) : assert(page >= 0 && page <= length - 1);

  /// Determine the number of pages.
  final int length;

  /// Current page index.
  /// This value should be clamped between 0 and [length] - 1
  final int page;

  /// Callback called when tapping a dot.
  /// It passes the tapped page index as parameter.
  final ValueChanged<int>? onTap;

  /// Returns the [Size] of a given item.
  /// These values are used to compute the layout using [layoutDelegate].
  /// If you want an animated items size, just return the largest bounds.
  ///
  /// Defaults to a constant 12.0 square.
  late final YaruPageIndicatorItemBuilder<Size>? itemSizeBuilder;

  /// Returns the [Widget] of a given item.
  ///
  /// Defaults to [YaruPageIndicatorItem].
  final YaruPageIndicatorItemBuilder<Widget>? itemBuilder;

  /// The cursor for a mouse pointer when it enters or is hovering over the widget.
  final MouseCursor? mouseCursor;

  /// Returns the [Widget] of the text based indicator.
  /// Be careful to use something small enough to fit in a small vertical constraints.
  ///
  /// Defaults to a basic [Text] like "2/12".
  /// You can custimize the text style with [textStyle].
  final YaruPageIndicatorTextBuilder? textBuilder;

  /// Text style used to customize the default text based indicator.
  /// Useless if you set a custom [textBuilder];
  ///
  /// Defaults to [TextTheme.bodySmall].
  final TextStyle? textStyle;

  /// Returns the accessible name of a page, for both the dots and the text
  /// based indicator. The page is 1-based, like the one given to [textBuilder].
  ///
  /// Defaults to an English "Page 2 of 12". Apps that are not in English must
  /// provide a localized builder.
  final YaruPageIndicatorSemanticLabelBuilder? semanticLabelBuilder;

  /// Controls the items spacing, depending on the vertical constraints.
  ///
  /// Defaults to [YaruPageIndicatorSteppedDelegate].
  late final YaruPageIndicatorLayoutDelegate? layoutDelegate;

  /// Duration of a size transition between two items.
  /// Use [Duration.zero] to disable transition.
  ///
  /// Defaults to [Duration.zero].
  final Duration? animationDuration;

  /// Curve used in a size transition between two items.
  ///
  /// Defaults to [Curves.linear].
  final Curve? animationCurve;

  @override
  State<YaruPageIndicator> createState() => _YaruPageIndicatorState();
}

class _YaruPageIndicatorState extends State<YaruPageIndicator> {
  late List<FocusNode> _nodes = List.generate(widget.length, _createNode);

  // The only dot reachable with Tab: the current page, unless the focus is
  // inside the indicator and has been moved with the arrow keys.
  late int _tabStop = widget.page;
  bool _hasFocus = false;

  FocusNode _createNode(int index) =>
      FocusNode(debugLabel: 'YaruPageIndicator item $index');

  @override
  void didUpdateWidget(YaruPageIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);

    final oldLength = _nodes.length;
    if (widget.length < oldLength) {
      final removed = _nodes.sublist(widget.length);
      _nodes = _nodes.sublist(0, widget.length);
      // The removed nodes are still attached until this frame is built.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final node in removed) {
          node.dispose();
        }
      });
    } else if (widget.length > oldLength) {
      _nodes = [
        ..._nodes,
        for (var i = oldLength; i < widget.length; i++) _createNode(i),
      ];
    }

    if (!_hasFocus || _tabStop >= widget.length) {
      _tabStop = widget.page;
    }
  }

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _onGroupFocusChange(bool hasFocus) {
    _hasFocus = hasFocus;
    if (!hasFocus && _tabStop != widget.page) {
      setState(() => _tabStop = widget.page);
    }
  }

  void _onItemFocusChange(int index, bool hasFocus) {
    if (hasFocus && _tabStop != index) {
      setState(() => _tabStop = index);
    }
  }

  void _move(_FocusMove move) {
    final last = widget.length - 1;
    final target = switch (move) {
      _FocusMove.previous => _tabStop - 1,
      _FocusMove.next => _tabStop + 1,
      _FocusMove.first => 0,
      _FocusMove.last => last,
    };
    _nodes[target.clamp(0, last)].requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final indicatorTheme = YaruPageIndicatorTheme.of(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final layoutDelegate =
        widget.layoutDelegate ??
        indicatorTheme?.layoutDelegate ??
        YaruPageIndicatorSteppedDelegate();
    final itemSizeBuilder =
        widget.itemSizeBuilder ??
        indicatorTheme?.itemSizeBuilder ??
        (_, __, ___) => const Size.square(12.0);
    final itemBuilder =
        widget.itemBuilder ??
        indicatorTheme?.itemBuilder ??
        (index, selectedIndex, _) => YaruPageIndicatorItem(
          selected: selectedIndex == index,
          animationDuration: widget.animationDuration,
          animationCurve: widget.animationCurve,
        );
    final interactive = widget.onTap != null;
    final states = {if (!interactive) WidgetState.disabled};
    final mouseCursor =
        WidgetStateProperty.resolveAs(widget.mouseCursor, states) ??
        indicatorTheme?.mouseCursor?.resolve(states) ??
        WidgetStateMouseCursor.clickable.resolve(states);
    final textStyle =
        widget.textStyle ??
        indicatorTheme?.textStyle ??
        theme.textTheme.bodySmall;
    final textBuilder =
        widget.textBuilder ??
        indicatorTheme?.textBuilder ??
        (page, length) => Text(
          '$page/$length',
          style: textStyle,
          textAlign: TextAlign.center,
        );
    final semanticLabelBuilder =
        widget.semanticLabelBuilder ??
        indicatorTheme?.semanticLabelBuilder ??
        _defaultSemanticLabel;

    final length = widget.length;
    final page = widget.page;
    final itemSizes = <Size>[];
    var maxHeight = 0.0;
    var maxWidth = 0.0;

    for (var i = 0; i < length; i++) {
      itemSizes.add(itemSizeBuilder(i, page, length));

      maxWidth = itemSizes[i].width > maxWidth ? itemSizes[i].width : maxWidth;
      maxHeight = itemSizes[i].height > maxHeight
          ? itemSizes[i].height
          : maxHeight;
    }

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: _onGroupFocusChange,
      child: Shortcuts(
        shortcuts: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): _FocusMoveIntent(
            isRtl ? _FocusMove.next : _FocusMove.previous,
          ),
          const SingleActivator(LogicalKeyboardKey.arrowRight):
              _FocusMoveIntent(isRtl ? _FocusMove.previous : _FocusMove.next),
          const SingleActivator(LogicalKeyboardKey.home):
              const _FocusMoveIntent(_FocusMove.first),
          const SingleActivator(LogicalKeyboardKey.end): const _FocusMoveIntent(
            _FocusMove.last,
          ),
        },
        child: Actions(
          actions: {
            _FocusMoveIntent: CallbackAction<_FocusMoveIntent>(
              onInvoke: (intent) {
                _move(intent.move);
                return null;
              },
            ),
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onTap?.call(_tabStop);
                return null;
              },
            ),
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final itemSpacing = layoutDelegate.calculateItemsSpacing(
                allItemsWidth: maxWidth * length,
                length: length,
                availableWidth: constraints.maxWidth,
              );

              if (null == itemSpacing) {
                return Semantics(
                  container: true,
                  label: semanticLabelBuilder(context, page + 1, length),
                  child: ExcludeSemantics(child: textBuilder(page + 1, length)),
                );
              }

              final row = Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: List<Widget>.generate(length, (index) {
                  return Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: index != 0 ? itemSpacing : 0,
                    ),
                    child: _buildSizedContainer(
                      width: itemSizes[index].width,
                      height: itemSizes[index].height,
                      child: Semantics(
                        container: true,
                        role: interactive ? SemanticsRole.tab : null,
                        button: interactive,
                        enabled: interactive ? true : null,
                        selected: index == page,
                        label: semanticLabelBuilder(context, index + 1, length),
                        child: Focus(
                          focusNode: _nodes[index],
                          canRequestFocus: interactive,
                          skipTraversal: index != _tabStop,
                          onFocusChange: (focused) =>
                              _onItemFocusChange(index, focused),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: interactive
                                ? () => widget.onTap!(index)
                                : null,
                            child: MouseRegion(
                              cursor: mouseCursor,
                              child: ExcludeSemantics(
                                child: Center(
                                  child: itemBuilder(index, page, length),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              );

              return interactive
                  ? Semantics(
                      container: true,
                      explicitChildNodes: true,
                      role: SemanticsRole.tabBar,
                      child: row,
                    )
                  : row;
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSizedContainer({
    required double width,
    required double height,
    required Widget child,
  }) {
    final animationDuration = widget.animationDuration ?? Duration.zero;
    final animationCurve = widget.animationCurve ?? Curves.linear;
    return animationDuration != Duration.zero
        ? AnimatedContainer(
            duration: animationDuration,
            curve: animationCurve,
            width: width,
            height: height,
            child: child,
          )
        : SizedBox(width: width, height: height, child: child);
  }
}

const _kUnselectedItemSizeFactor = 2 / 3;

/// Default item used in [YaruPageIndicator.itemBuilder].
/// Looks like a simple dot grey when unselected, and accented when selected.
///
/// Unless [size] is set, the selected item is also larger than unselected
/// items, so the selection does not rely on color alone.
class YaruPageIndicatorItem extends StatelessWidget {
  /// Default item used in [YaruPageIndicator.itemBuilder].
  /// Looks like a simple dot grey when unselected, and accented when selected.
  const YaruPageIndicatorItem({
    super.key,
    required this.selected,
    this.size,
    this.animationDuration,
    this.animationCurve,
    this.borderRadius,
  });

  /// Define if this is a selected item.
  final bool selected;

  /// Optionnal item size.
  ///
  /// If null, a selected item fills the available space and an unselected
  /// item fills two thirds of it.
  final Size? size;

  /// Duration of a transition between two items.
  /// Use [Duration.zero] to disable transition.
  ///
  /// Defaults to [Duration.zero].
  final Duration? animationDuration;

  /// Curve used in a transition between two items.
  ///
  /// Defaults to [Curves.linear].
  final Curve? animationCurve;

  final BorderRadiusGeometry? borderRadius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final decoration = BoxDecoration(
      color: selected
          ? theme.colorScheme.primary
          : theme.colorScheme.onSurface.withValues(alpha: 0.6),
      shape: borderRadius == null ? BoxShape.circle : BoxShape.rectangle,
      borderRadius: borderRadius,
    );
    final animationDuration = this.animationDuration ?? Duration.zero;
    final animationCurve = this.animationCurve ?? Curves.linear;

    final animated = animationDuration != Duration.zero;

    final item = animated
        ? AnimatedContainer(
            width: size?.width,
            height: size?.height,
            duration: animationDuration,
            curve: animationCurve,
            decoration: decoration,
          )
        : Container(
            width: size?.width,
            height: size?.height,
            decoration: decoration,
          );

    if (size != null) return item;

    final sizeFactor = selected ? 1.0 : _kUnselectedItemSizeFactor;

    return animated
        ? AnimatedFractionallySizedBox(
            duration: animationDuration,
            curve: animationCurve,
            widthFactor: sizeFactor,
            heightFactor: sizeFactor,
            child: item,
          )
        : FractionallySizedBox(
            widthFactor: sizeFactor,
            heightFactor: sizeFactor,
            child: item,
          );
  }
}

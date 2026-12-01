import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yaru/icons.dart';

import 'yaru_icon_button.dart';

/// A numeric text field with controls to step between [min] and [max].
///
/// The field is the only keyboard stop. Use the arrow keys to step, Page Up
/// and Page Down to take larger steps, and Ctrl+Home or Ctrl+End to jump to a
/// limit. The mouse wheel steps the value only while the field is focused.
class YaruSpinBox extends StatefulWidget {
  const YaruSpinBox({
    super.key,
    required this.value,
    this.onChanged,
    this.min = 0,
    this.max = 100,
    this.step = 1,
    this.pageStep,
    this.decimals = 0,
    this.decoration = const InputDecoration(),
    this.increaseSemanticLabel,
    this.decreaseSemanticLabel,
    this.formatErrorText,
    this.rangeErrorTextBuilder,
    this.focusNode,
    this.autofocus = false,
  }) : assert(value > double.negativeInfinity && value < double.infinity),
       assert(min > double.negativeInfinity && max < double.infinity),
       assert(min <= max),
       assert(step > 0 && step < double.infinity),
       assert(pageStep == null || (pageStep > 0 && pageStep < double.infinity)),
       assert(decimals >= 0 && decimals <= 20);

  /// The value supplied by the parent, clamped to the displayed range.
  final double value;

  /// Called when a step changes the value or a draft is committed by submitting
  /// it or leaving the field. Drafts that don't match the configured number
  /// format are reverted; other drafts are clamped to the displayed range.
  ///
  /// Update [value] with the accepted value on rebuild. A null callback
  /// disables the control.
  final ValueChanged<double>? onChanged;

  /// The inclusive lower bound, rounded up to [decimals].
  final double min;

  /// The inclusive upper bound, rounded down to [decimals].
  final double max;

  /// The amount added or subtracted by each step.
  ///
  /// Must be exactly representable at [decimals] decimal places.
  final double step;

  /// The amount added or subtracted by Page Up and Page Down.
  ///
  /// Defaults to ten times [step]. Like [step], it must be representable at
  /// [decimals] decimal places.
  final double? pageStep;

  /// The number of digits to display after the decimal point, from 0 to 20.
  ///
  /// Values use the locale's decimal separator. A period is also accepted
  /// when typing. Grouping separators are not supported.
  ///
  /// The control is disabled if the displayed range has fewer than two values.
  final int decimals;

  /// The decoration for the text field, including its label.
  ///
  /// An [InputDecoration.errorText] overrides the generated validation message.
  /// [InputDecoration.suffixIconConstraints] can cap the supplied suffix
  /// icon's size, but does not cap the step buttons.
  final InputDecoration decoration;

  /// The accessible name and tooltip for the increase button.
  ///
  /// Defaults to 'Increase'. Supply a translated label when needed.
  final String? increaseSemanticLabel;

  /// The accessible name and tooltip for the decrease button.
  ///
  /// Defaults to 'Decrease'. Supply a translated label when needed.
  final String? decreaseSemanticLabel;

  /// The error shown and announced while the draft has an invalid number format.
  ///
  /// Defaults to 'Enter a whole number' when [decimals] is zero, or 'Enter a
  /// number' otherwise. Supply a translated message when needed.
  final String? formatErrorText;

  /// Builds the error shown and announced while the draft is out of range,
  /// from the formatted [min] and [max].
  ///
  /// Defaults to 'Enter a value between {min} and {max}'. Supply a translated
  /// message when needed.
  final String Function(String min, String max)? rangeErrorTextBuilder;

  /// The focus node for the text field.
  final FocusNode? focusNode;

  /// Whether the text field should take focus automatically.
  final bool autofocus;

  @override
  State<YaruSpinBox> createState() => _YaruSpinBoxState();
}

class _YaruSpinBoxState extends State<YaruSpinBox> {
  static const _errorAnnouncementDelay = Duration(milliseconds: 700);

  final _tapGroup = Object();
  late final TextEditingController _controller;
  late FocusNode _focusNode;
  late _SpinRange _range;
  BigInt? _value;
  String _decimalSeparator = '.';
  bool _announcementPending = false;
  Timer? _errorAnnouncementTimer;

  bool get _enabled => widget.onChanged != null && _range.min < _range.max;

  @override
  void initState() {
    super.initState();
    _range = _SpinRange(widget);
    _value = _range.normalize(widget.value);
    _controller = TextEditingController(text: _formattedValue);
    _attachFocusNode();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Intl.verifiedLocale(
      Localizations.localeOf(context).toString(),
      NumberFormat.localeExists,
      onFailure: (_) => 'en',
    );
    final separator = NumberFormat.decimalPattern(locale).symbols.DECIMAL_SEP;
    if (separator == _decimalSeparator) return;

    final text = _canonicalDraft(_controller.text).replaceFirst('.', separator);
    _decimalSeparator = separator;
    if (text != _controller.text) {
      _controller.value = _controller.value.copyWith(
        text: text,
        composing: TextRange.empty,
      );
    }
  }

  @override
  void didUpdateWidget(YaruSpinBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    final rangeChanged =
        widget.min != oldWidget.min ||
        widget.max != oldWidget.max ||
        widget.decimals != oldWidget.decimals;
    if (rangeChanged ||
        widget.step != oldWidget.step ||
        widget.pageStep != oldWidget.pageStep) {
      _range = _SpinRange(widget);
    }

    final value = _range.normalize(widget.value);
    final parentReplacedValue =
        widget.value != oldWidget.value &&
        (_value == null || widget.value != _range.toDouble(_value!));
    if (rangeChanged || parentReplacedValue || !_enabled) {
      _cancelErrorAnnouncement();
    }
    if (rangeChanged || parentReplacedValue || value != _value || !_enabled) {
      _value = value;
      _updateText();
    }

    if (widget.focusNode != oldWidget.focusNode) {
      _detachFocusNode(oldWidget.focusNode);
      _attachFocusNode();
    }
  }

  void _attachFocusNode() {
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_handleFocusChanged);
  }

  void _detachFocusNode(FocusNode? externalNode) {
    _focusNode.removeListener(_handleFocusChanged);
    if (externalNode == null) _focusNode.dispose();
  }

  void _handleFocusChanged() {
    if (_focusNode.hasFocus) return;
    _cancelErrorAnnouncement();
    if (_enabled) _commit();
  }

  @override
  void dispose() {
    _cancelErrorAnnouncement();
    _detachFocusNode(widget.focusNode);
    _controller.dispose();
    super.dispose();
  }

  String _format(BigInt value) =>
      _range.format(value).replaceFirst('.', _decimalSeparator);

  String get _formattedValue => _value == null ? '' : _format(_value!);

  void _updateText() {
    final text = _formattedValue;
    if (text == _controller.text) return;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  String _canonicalDraft(String text) =>
      text.replaceAll(_decimalSeparator, '.');

  BigInt? get _parsedDraft =>
      _range.parseDraft(_canonicalDraft(_controller.text));

  BigInt _clampDraft(BigInt? draft) => _range.clamp(draft ?? _value!);

  BigInt _steppedValue(BigInt draft, BigInt delta) =>
      _range.clamp(draft + delta);

  BigInt? _availableStep(BigInt? parsed, BigInt delta) {
    if (!_enabled) return null;
    final draft = _clampDraft(parsed);
    final next = _steppedValue(draft, delta);
    final value = _range.toDouble(next);
    return value == _range.toDouble(draft) && value == _range.toDouble(_value!)
        ? null
        : next;
  }

  void _setValue(BigInt units) {
    _cancelErrorAnnouncement();
    final value = _range.toDouble(units);
    final changed = value != _range.toDouble(_value!);
    setState(() {
      _value = _range.normalize(value);
      _updateText();
    });
    if (changed) widget.onChanged?.call(value);
  }

  void _commit() {
    if (!_enabled) return;
    final draft = _parsedDraft;
    final value = _clampDraft(draft);
    _setValue(value);
    if (draft != value) _announceValue(allowWhileFocused: true);
  }

  String? _errorText(BigInt? draft) {
    if (!_enabled ||
        (draft != null && draft >= _range.min && draft <= _range.max) ||
        widget.decoration.error != null) {
      return null;
    }
    if (widget.decoration.errorText case final errorText?) {
      return errorText;
    }
    if (draft == null) {
      return widget.formatErrorText ??
          (widget.decimals == 0 ? 'Enter a whole number' : 'Enter a number');
    }
    final min = _format(_range.min);
    final max = _format(_range.max);
    return widget.rangeErrorTextBuilder?.call(min, max) ??
        'Enter a value between $min and $max';
  }

  void _cancelErrorAnnouncement() {
    _errorAnnouncementTimer?.cancel();
    _errorAnnouncementTimer = null;
  }

  void _handleDraftChanged() {
    setState(() {});
    _cancelErrorAnnouncement();
    final errorText = _errorText(_parsedDraft);
    if (errorText == null || !MediaQuery.supportsAnnounceOf(context)) return;
    _errorAnnouncementTimer = Timer(_errorAnnouncementDelay, () {
      _errorAnnouncementTimer = null;
      if (!mounted ||
          !_focusNode.hasFocus ||
          _errorText(_parsedDraft) != errorText) {
        return;
      }
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          errorText,
          Directionality.of(context),
        ),
      );
    });
  }

  void _step(BigInt delta) =>
      _setValue(_steppedValue(_clampDraft(_parsedDraft), delta));

  void _announceValue({bool allowWhileFocused = false}) {
    if (_announcementPending || !MediaQuery.supportsAnnounceOf(context)) return;
    _announcementPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _announcementPending = false;
      if (!mounted ||
          _value == null ||
          (!allowWhileFocused && _focusNode.hasFocus)) {
        return;
      }
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          _formattedValue,
          Directionality.of(context),
        ),
      );
    });
  }

  Widget _stepButton(BigInt delta, BigInt? next) {
    final decrease = delta.isNegative;
    return _SpinButton(
      icon: decrease ? YaruIcons.minus : YaruIcons.plus,
      label: decrease
          ? widget.decreaseSemanticLabel ?? 'Decrease'
          : widget.increaseSemanticLabel ?? 'Increase',
      // The input decoration replaces the icon button theme for its suffix,
      // so pass the app's theme through.
      style: IconButtonTheme.of(context).style,
      onStep: next != null
          ? () {
              final next = _availableStep(_parsedDraft, delta);
              if (next == null) return false;
              _setValue(next);
              return _availableStep(_parsedDraft, delta) != null;
            }
          : null,
      onFinished: _announceValue,
    );
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (!_enabled ||
        !_focusNode.hasFocus ||
        event is KeyUpEvent ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final previousValue = _value;
    if (keyboard.isControlPressed) {
      if (key == LogicalKeyboardKey.home ||
          key == LogicalKeyboardKey.pageDown) {
        _setValue(_range.min);
      } else if (key == LogicalKeyboardKey.end ||
          key == LogicalKeyboardKey.pageUp) {
        _setValue(_range.max);
      } else {
        return KeyEventResult.ignored;
      }
    } else {
      final delta = switch (key) {
        LogicalKeyboardKey.arrowUp => _range.step,
        LogicalKeyboardKey.arrowDown => -_range.step,
        LogicalKeyboardKey.pageUp => _range.pageStep,
        LogicalKeyboardKey.pageDown => -_range.pageStep,
        _ => null,
      };
      if (delta == null) return KeyEventResult.ignored;
      _step(delta);
    }

    // Orca treats these keys as caret navigation and ignores the text change.
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.linux &&
        _value != previousValue) {
      _announceValue(allowWhileFocused: true);
    }
    return KeyEventResult.handled;
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (!_enabled ||
        !_focusNode.hasFocus ||
        event is! PointerScrollEvent ||
        event.kind != PointerDeviceKind.mouse ||
        event.scrollDelta.dy == 0) {
      return;
    }

    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      _step(event.scrollDelta.dy < 0 ? _range.step : -_range.step);
      event.respond(allowPlatformDefault: false);
    });
  }

  InputDecoration _decoration(
    bool invalid,
    String? errorText,
    List<Widget> stepButtons,
  ) {
    Widget? decorative(Widget? child) =>
        child == null ? null : ExcludeFocusTraversal(child: child);

    final decoration = widget.decoration;
    final suffixConstraints =
        decoration.suffixIconConstraints ??
        InputDecorationTheme.of(context).suffixIconConstraints;
    final suffixIcon = decoration.suffixIcon;
    return decoration.copyWith(
      icon: decorative(decoration.icon),
      label: decorative(decoration.label),
      hint: decorative(decoration.hint),
      helper: decorative(decoration.helper),
      prefix: decorative(decoration.prefix),
      prefixIcon: decorative(decoration.prefixIcon),
      suffix: decorative(decoration.suffix),
      suffixIcon: TextFieldTapRegion(
        groupId: _tapGroup,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(end: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (suffixIcon != null)
                Flexible(
                  child: ExcludeFocusTraversal(
                    child: suffixConstraints == null
                        ? suffixIcon
                        : ConstrainedBox(
                            constraints: suffixConstraints,
                            child: suffixIcon,
                          ),
                  ),
                ),
              ...stepButtons,
            ],
          ),
        ),
      ),
      suffixIconConstraints: suffixConstraints == null
          ? null
          : BoxConstraints(
              minWidth: suffixConstraints.minWidth,
              minHeight: suffixConstraints.minHeight,
            ),
      counter: decorative(decoration.counter),
      errorText: errorText ?? decoration.errorText,
      error:
          decorative(decoration.error) ??
          (invalid && errorText == null && decoration.errorText == null
              ? const SizedBox.shrink()
              : null),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = _parsedDraft;
    final increase = _availableStep(draft, _range.step);
    final decrease = _availableStep(draft, -_range.step);
    final invalid =
        _enabled && (draft == null || draft < _range.min || draft > _range.max);
    final errorText = _errorText(draft);
    String? format(BigInt? units) => units == null ? null : _format(units);
    VoidCallback? stepAction(BigInt? next, BigInt delta) =>
        next == null ? null : () => _step(delta);

    return Listener(
      onPointerSignal: _handlePointerSignal,
      child: Focus(
        canRequestFocus: false,
        onKeyEvent: _handleKey,
        child: Semantics(
          minValue: format(_value == null ? null : _range.min),
          maxValue: format(_value == null ? null : _range.max),
          increasedValue: format(increase),
          decreasedValue: format(decrease),
          onIncrease: stepAction(increase, _range.step),
          onDecrease: stepAction(decrease, -_range.step),
          validationResult: invalid
              ? SemanticsValidationResult.invalid
              : SemanticsValidationResult.none,
          child: TextField(
            groupId: _tapGroup,
            controller: _controller,
            focusNode: _focusNode,
            autofocus: widget.autofocus,
            enabled: _enabled,
            decoration: _decoration(invalid, errorText, [
              _stepButton(-_range.step, decrease),
              _stepButton(_range.step, increase),
            ]),
            keyboardType: TextInputType.numberWithOptions(
              signed: widget.min < 0,
              decimal: widget.decimals > 0,
            ),
            inputFormatters: [
              TextInputFormatter.withFunction((oldValue, newValue) {
                return !newValue.composing.isCollapsed ||
                        _range.matchDraft(_canonicalDraft(newValue.text)) !=
                            null
                    ? newValue
                    : oldValue;
              }),
            ],
            onChanged: (_) => _handleDraftChanged(),
            onSubmitted: (_) => _commit(),
          ),
        ),
      ),
    );
  }
}

class _SpinButton extends StatefulWidget {
  const _SpinButton({
    required this.icon,
    required this.label,
    required this.style,
    required this.onStep,
    required this.onFinished,
  });

  final IconData icon;
  final String label;
  final ButtonStyle? style;

  /// Steps once and returns whether another step in the same direction is
  /// still possible, which is when a hold keeps repeating.
  final bool Function()? onStep;
  final VoidCallback onFinished;

  @override
  State<_SpinButton> createState() => _SpinButtonState();
}

class _SpinButtonState extends State<_SpinButton> {
  static const _initialDelay = Duration(milliseconds: 500);
  static const _repeatDelay = Duration(milliseconds: 50);

  int? _pointer;
  Timer? _timer;
  bool _ignoreButtonTap = false;
  bool _stepPending = false;

  @override
  void didUpdateWidget(_SpinButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onStep == null) _timer?.cancel();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pointer = null;
    super.dispose();
  }

  void _press(PointerDownEvent event) {
    final step = widget.onStep;
    if (_pointer != null || step == null || event.buttons != kPrimaryButton) {
      return;
    }

    _ignoreButtonTap = true;
    _pointer = event.pointer;
    _stepPending = true;
    // Step after this pointer-down dispatch so the resulting rebuild can't
    // disturb the button's gesture. A release in the same pointer packet runs
    // the step first instead.
    scheduleMicrotask(() {
      if (!mounted || _pointer != event.pointer || !_runPendingStep()) return;
      _timer = Timer(_initialDelay, () {
        if (widget.onStep?.call() != true) return;
        _timer = Timer.periodic(_repeatDelay, (timer) {
          if (widget.onStep?.call() != true) timer.cancel();
        });
      });
    });
  }

  bool _runPendingStep() {
    if (!_stepPending) return false;
    _stepPending = false;
    return widget.onStep?.call() == true;
  }

  void _stopRepeating() {
    _timer?.cancel();
    _timer = null;
  }

  void _release(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _stopRepeating();
    _runPendingStep();
    if (event is PointerCancelEvent) _ignoreButtonTap = false;
    _pointer = null;
    scheduleMicrotask(() {
      if (mounted) setState(() {});
    });
    widget.onFinished();
  }

  void _stepOnce() {
    widget.onStep?.call();
    widget.onFinished();
  }

  void _handleButtonTap() {
    // The pointer press has already stepped.
    if (_ignoreButtonTap) {
      _ignoreButtonTap = false;
      return;
    }
    _stepOnce();
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer == _pointer &&
        ((event.buttons & kPrimaryButton) == 0 ||
            !(Offset.zero & context.size!).contains(event.localPosition))) {
      _stopRepeating();
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onStep != null;
    // Keep a held button enabled until release, even at a limit, so its
    // gesture isn't interrupted.
    final buttonEnabled = enabled || _pointer != null;

    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: widget.label,
      onTap: enabled ? _stepOnce : null,
      child: Tooltip(
        message: widget.label,
        triggerMode: TooltipTriggerMode.manual,
        excludeFromSemantics: true,
        child: ExcludeFocus(
          child: ExcludeSemantics(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _press,
              onPointerUp: _release,
              onPointerCancel: _release,
              onPointerMove: _move,
              child: GestureDetector(
                excludeFromSemantics: true,
                behavior: HitTestBehavior.opaque,
                // The listener has already handled the press. Don't let the
                // TextField interpret the same tap as a cursor placement.
                onTap: () {},
                child: YaruIconButton(
                  hasFocusBorder: false,
                  icon: Icon(widget.icon),
                  onPressed: buttonEnabled ? _handleButtonTap : null,
                  style: widget.style,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Keep arithmetic in decimal units so adding a step never accumulates binary
// floating-point error, and rounding bounds never expands the caller's range.
class _SpinRange {
  _SpinRange(YaruSpinBox widget) : decimals = widget.decimals {
    final sign = widget.min < 0 ? '-?' : '';
    // Keep an invalid decimal visible instead of dropping its separator.
    final fraction = decimals == 0 ? '[0-9]*' : '[0-9]{0,$decimals}';
    _draftPattern = RegExp('^($sign)([0-9]*)(?:\\.($fraction))?\$');
    min = units(widget.min, roundUp: true);
    max = units(widget.max, roundUp: false);
    step = units(widget.step);
    assert(
      step > BigInt.zero && toDouble(step) == widget.step,
      'step must be representable at $decimals decimal places.',
    );
    final page = widget.pageStep;
    pageStep = page == null ? step * BigInt.from(10) : units(page);
    assert(
      page == null || (pageStep > BigInt.zero && toDouble(pageStep) == page),
      'pageStep must be representable at $decimals decimal places.',
    );
  }

  final int decimals;
  late final RegExp _draftPattern;
  late final BigInt min;
  late final BigInt max;
  late final BigInt step;
  late final BigInt pageStep;

  RegExpMatch? matchDraft(String text) {
    final match = _draftPattern.firstMatch(text);
    return match?.end == text.length ? match : null;
  }

  BigInt? parseDraft(String text) {
    final match = matchDraft(text);
    if (match == null || (decimals == 0 && match[3] != null)) return null;
    final integer = match[2]!;
    final fraction = match[3] ?? '';
    if (integer.isEmpty && fraction.isEmpty) return null;
    return BigInt.parse(
      '${match[1]}$integer${fraction.padRight(decimals, '0')}',
    );
  }

  BigInt units(double value, {bool? roundUp}) {
    final parts = value.abs().toString().split('e');
    final digits = parts.first.split('.');
    final fraction = digits.length == 1 ? '' : digits.last;
    final exponent = parts.length == 1 ? 0 : int.parse(parts.last);
    final places = decimals + exponent - fraction.length;
    final magnitude = BigInt.parse(digits.first + fraction);
    final negative = value < 0;
    final scale = BigInt.from(10).pow(places.abs());
    if (places >= 0) return (negative ? -magnitude : magnitude) * scale;

    var result = magnitude ~/ scale;
    final remainder = magnitude % scale;
    if (roundUp == null
        ? remainder * BigInt.two >= scale
        : remainder != BigInt.zero && roundUp != negative) {
      result += BigInt.one;
    }
    return negative ? -result : result;
  }

  BigInt clamp(BigInt value) => value < min ? min : (value > max ? max : value);

  BigInt? normalize(double value) => min > max ? null : clamp(units(value));

  double toDouble(BigInt value) => double.parse(format(value));

  String format(BigInt value) {
    if (decimals == 0) return value.toString();
    final digits = value.abs().toString().padLeft(decimals + 1, '0');
    final point = digits.length - decimals;
    return '${value.isNegative ? '-' : ''}'
        '${digits.substring(0, point)}.${digits.substring(point)}';
  }
}

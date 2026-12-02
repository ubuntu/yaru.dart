part of 'yaru_spin_box.dart';

// Keep arithmetic in decimal units so stepping never accumulates binary
// floating-point error, and rounding bounds never expands the caller's range.
class _SpinBoxLogic {
  _SpinBoxLogic({
    required double minValue,
    required double maxValue,
    required double step,
    required double? pageStep,
    required this.decimals,
    BigInt? currentValue,
  }) : _value = currentValue {
    // Keep an invalid sign or decimal visible instead of dropping it.
    final fraction = decimals == 0 ? '[0-9]*' : '[0-9]{0,$decimals}';
    _draftPattern = RegExp('^(-?)([0-9]*)(?:\\.($fraction))?\$');
    min = units(minValue, roundUp: true);
    max = units(maxValue, roundUp: false);
    // Doubles keep every decimal with up to 15 significant digits distinct.
    assert(
      (min.abs() > max.abs() ? min : max).abs().toString().length <= 15,
      'min, max, and decimals need more than 15 significant digits.',
    );
    stepSize = units(step);
    assert(
      stepSize > BigInt.zero && toDouble(stepSize) == step,
      'step must be representable at $decimals decimal places.',
    );
    pageStepUnits = pageStep == null
        ? stepSize * BigInt.from(10)
        : units(pageStep);
    assert(
      pageStep == null ||
          (pageStepUnits > BigInt.zero && toDouble(pageStepUnits) == pageStep),
      'pageStep must be representable at $decimals decimal places.',
    );
  }

  final int decimals;
  late final RegExp _draftPattern;
  late final BigInt min;
  late final BigInt max;
  late final BigInt stepSize;
  late final BigInt pageStepUnits;
  BigInt? _value;

  BigInt? get value => _value;
  BigInt get pageStep => pageStepUnits;

  BigInt? normalize(double value) => min > max ? null : clamp(units(value));

  void setValueFromDouble(double value) {
    _value = normalize(value);
  }

  ({double value, bool changed}) setValue(BigInt units) {
    final value = toDouble(units);
    final previous = _value;
    _value = normalize(value);
    return (
      value: value,
      changed: previous == null || value != toDouble(previous),
    );
  }

  ({double value, bool changed, bool corrected}) commitDraft(
    String draftText, {
    required _NumberSymbols symbols,
  }) {
    final draft = parseDraft(draftText, symbols: symbols);
    final committed = clampDraft(draft);
    final update = setValue(committed);
    return (
      value: update.value,
      changed: update.changed,
      corrected: draft != committed,
    );
  }

  bool matchesDraft(String text, {required _NumberSymbols symbols}) =>
      _matchDraft(symbols.canonicalize(text)) != null;

  BigInt? parseDraft(String text, {required _NumberSymbols symbols}) {
    final match = _matchDraft(symbols.canonicalize(text));
    if (match == null || (decimals == 0 && match[3] != null)) return null;
    final integer = match[2]!;
    final fraction = match[3] ?? '';
    if (integer.isEmpty && fraction.isEmpty) return null;
    return BigInt.parse(
      '${match[1]}$integer${fraction.padRight(decimals, '0')}',
    );
  }

  RegExpMatch? _matchDraft(String canonical) {
    final match = _draftPattern.firstMatch(canonical);
    return match?.end == canonical.length ? match : null;
  }

  bool isDraftValid(BigInt? draft) =>
      draft != null && draft >= min && draft <= max;

  BigInt? availableStep(BigInt? parsedDraft, BigInt delta) {
    final draft = clampDraft(parsedDraft);
    final next = step(draft, delta);
    final value = toDouble(next);
    return value == toDouble(draft) && value == toDouble(_value!) ? null : next;
  }

  BigInt step(BigInt? parsedDraft, BigInt delta) =>
      clamp(clampDraft(parsedDraft) + delta);

  BigInt clampDraft(BigInt? draft) => clamp(draft ?? _value!);

  BigInt clamp(BigInt value) => value < min ? min : (value > max ? max : value);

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

  double toDouble(BigInt value) => double.parse(_formatUnits(value));

  String format(BigInt value, {required _NumberSymbols symbols}) =>
      symbols.localize(_formatUnits(value));

  String _formatUnits(BigInt value) {
    if (decimals == 0) return value.toString();
    final digits = value.abs().toString().padLeft(decimals + 1, '0');
    final point = digits.length - decimals;
    return '${value.isNegative ? '-' : ''}'
        '${digits.substring(0, point)}.${digits.substring(point)}';
  }
}

// Converts between a locale's digits and decimal separator and the ASCII
// digits and period that the logic parses. ASCII input is always accepted.
@immutable
class _NumberSymbols {
  const _NumberSymbols({this.decimalSeparator = '.', this.zeroDigit = '0'});

  final String decimalSeparator;
  final String zeroDigit;

  String canonicalize(String text) =>
      _mapDigits(text.replaceAll(decimalSeparator, '.'), zeroDigit, '0');

  String localize(String canonical) =>
      _mapDigits(canonical, '0', zeroDigit).replaceFirst('.', decimalSeparator);

  static String _mapDigits(String text, String fromZero, String toZero) {
    if (fromZero == toZero) return text;
    final from = fromZero.codeUnitAt(0);
    final to = toZero.codeUnitAt(0);
    return String.fromCharCodes(
      text.codeUnits.map(
        (unit) => unit >= from && unit <= from + 9 ? unit - from + to : unit,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _NumberSymbols &&
      other.decimalSeparator == decimalSeparator &&
      other.zeroDigit == zeroDigit;

  @override
  int get hashCode => Object.hash(decimalSeparator, zeroDigit);
}

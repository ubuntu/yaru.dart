import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import 'package:yaru/icons.dart';
import 'package:yaru/widgets.dart';

typedef DateTimeCallback = void Function(DateTime datetime);

const int _maxMonthRowCount = 6;

/// Base size of the day picker, scaled with the text scale factor.
const double _kPickerWidth = 200;
const double _kGridHeight = 200;

/// The largest text scale factor the picker grows with. Beyond it, the
/// picker keeps its size and its labels scale down to fit.
const double _kMaxPickerScale = 2;

/// Opacity of days that belong to the previous or next month. Dimmed, but
/// still above the WCAG AA contrast ratio for text (4.5:1) with Yaru themes.
const double _kOutOfMonthAlpha = .7;

/// Opacity of days outside of `firstDate` and `lastDate`.
const double _kDisabledAlpha = .3;

class YaruMonthGrid extends StatelessWidget {
  const YaruMonthGrid({
    super.key,
    required this.displayedMonth,
    required this.dayItemBuilder,
    this.dayHeaderBuilder,
  });

  final DateTime displayedMonth;

  final Widget Function(DateTime day) dayItemBuilder;

  final Widget Function(int index)? dayHeaderBuilder;

  /// The days shown by a grid displaying [month], previous and next month
  /// days included.
  static List<DateTime> daysOf(
    DateTime month,
    MaterialLocalizations localizations,
  ) {
    final year = month.year;
    final monthNumber = month.month;
    final dayOffset = DateUtils.firstDayOffset(
      year,
      monthNumber,
      localizations,
    );
    return List.generate(
      DateTime.daysPerWeek * _maxMonthRowCount,
      (i) => DateTime(year, monthNumber, i - dayOffset + 1),
    );
  }

  List<Widget> _buildHeaderItems(MaterialLocalizations localizations) {
    if (dayHeaderBuilder == null) {
      return [];
    }

    final items = <Widget>[];
    for (
      var i = localizations.firstDayOfWeekIndex;
      items.length < DateTime.daysPerWeek;
      i = (i + 1) % DateTime.daysPerWeek
    ) {
      items.add(ExcludeSemantics(child: dayHeaderBuilder!.call(i)));
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);

    final items = <Widget>[];
    items.addAll(_buildHeaderItems(localizations));
    items.addAll(daysOf(displayedMonth, localizations).map(dayItemBuilder));

    return GridView.custom(
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: dayHeaderBuilder != null
          ? const _YaruMonthGridDelegate(headerRow: true)
          : const _YaruMonthGridDelegate(headerRow: false),
      childrenDelegate: SliverChildListDelegate(
        items,
        addRepaintBoundaries: false,
      ),
    );
  }
}

class _YaruMonthGridDelegate extends SliverGridDelegate {
  const _YaruMonthGridDelegate({required this.headerRow});

  final bool headerRow;

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    const columnCount = DateTime.daysPerWeek;
    final tileWidth = constraints.crossAxisExtent / columnCount;
    final maxMonthRowCount = _maxMonthRowCount + (headerRow ? 1 : 0);
    final tileHeight = (constraints.viewportMainAxisExtent / maxMonthRowCount)
        .truncate()
        .toDouble();

    return SliverGridRegularTileLayout(
      childCrossAxisExtent: tileWidth,
      childMainAxisExtent: tileHeight,
      crossAxisCount: columnCount,
      crossAxisStride: tileWidth,
      mainAxisStride: tileHeight,
      reverseCrossAxis: axisDirectionIsReversed(constraints.crossAxisDirection),
    );
  }

  @override
  bool shouldRelayout(_YaruMonthGridDelegate oldDelegate) => false;
}

/// A calendar to pick a day, following the WAI-ARIA date grid pattern.
///
/// The day grid is a single tab stop. Inside it, the arrow keys move by day
/// and week, Home and End go to the start and end of the week, Page Up and
/// Page Down change the month, and Shift with Page Up and Page Down changes
/// the year. Escape leaves the month and year selection.
class YaruDayPicker extends StatefulWidget {
  YaruDayPicker({
    super.key,
    this.initialDate,
    DateTime? currentDate,
    required this.firstDate,
    required this.lastDate,
    this.onDaySelected,
    this.autofocus = false,
    this.previousMonthSemanticLabel,
    this.nextMonthSemanticLabel,
    this.monthYearToggleSemanticLabel,
    this.previousMonthsSemanticLabel,
    this.nextMonthsSemanticLabel,
    this.previousYearsSemanticLabel,
    this.nextYearsSemanticLabel,
    this.currentMonthSemanticLabel,
    this.currentYearSemanticLabel,
  }) : _currentDate = currentDate ?? DateTime.now();

  final DateTime? initialDate;

  /// The date highlighted as today. Defaults to [DateTime.now].
  final DateTime _currentDate;

  final DateTime firstDate;

  final DateTime lastDate;

  final DateTimeCallback? onDaySelected;

  /// Whether the day grid takes the focus once the picker is shown.
  final bool autofocus;

  /// Defaults to [MaterialLocalizations.previousMonthTooltip].
  final String? previousMonthSemanticLabel;

  /// Defaults to [MaterialLocalizations.nextMonthTooltip].
  final String? nextMonthSemanticLabel;

  /// Hint of the button switching between days and months and years.
  /// Defaults to [MaterialLocalizations.selectYearSemanticsLabel].
  final String? monthYearToggleSemanticLabel;

  /// Defaults to 'Previous months'.
  final String? previousMonthsSemanticLabel;

  /// Defaults to 'Next months'.
  final String? nextMonthsSemanticLabel;

  /// Defaults to 'Previous years'.
  final String? previousYearsSemanticLabel;

  /// Defaults to 'Next years'.
  final String? nextYearsSemanticLabel;

  /// Appended to the label of the current month. Defaults to 'Current'.
  final String? currentMonthSemanticLabel;

  /// Appended to the label of the current year. Defaults to 'Current'.
  final String? currentYearSemanticLabel;

  @override
  State<YaruDayPicker> createState() => _YaruDayPickerState();
}

class _YaruDayPickerState extends State<YaruDayPicker> {
  /// Always the first day of the displayed month.
  late DateTime _displayedMonth;
  DateTime? _selectedDay;

  /// The day holding the focus while the grid is focused.
  DateTime? _focusedDay;

  bool _yearSelectionMode = false;

  late final FocusNode _gridFocusNode = FocusNode(debugLabel: 'Day grid');

  late final Map<ShortcutActivator, Intent> _gridShortcuts = {
    const SingleActivator(LogicalKeyboardKey.arrowLeft):
        const DirectionalFocusIntent(TraversalDirection.left),
    const SingleActivator(LogicalKeyboardKey.arrowRight):
        const DirectionalFocusIntent(TraversalDirection.right),
    const SingleActivator(LogicalKeyboardKey.arrowUp):
        const DirectionalFocusIntent(TraversalDirection.up),
    const SingleActivator(LogicalKeyboardKey.arrowDown):
        const DirectionalFocusIntent(TraversalDirection.down),
    const SingleActivator(LogicalKeyboardKey.home): const _WeekEdgeIntent(
      end: false,
    ),
    const SingleActivator(LogicalKeyboardKey.end): const _WeekEdgeIntent(
      end: true,
    ),
    const SingleActivator(LogicalKeyboardKey.pageUp): const _ChangeMonthIntent(
      -1,
    ),
    const SingleActivator(LogicalKeyboardKey.pageDown):
        const _ChangeMonthIntent(1),
    const SingleActivator(LogicalKeyboardKey.pageUp, shift: true):
        const _ChangeMonthIntent(-DateTime.monthsPerYear),
    const SingleActivator(LogicalKeyboardKey.pageDown, shift: true):
        const _ChangeMonthIntent(DateTime.monthsPerYear),
  };

  late final Map<Type, Action<Intent>> _gridActions = {
    NextFocusIntent: CallbackAction<NextFocusIntent>(
      onInvoke: (_) {
        _gridFocusNode.requestFocus();
        return _gridFocusNode.nextFocus();
      },
    ),
    PreviousFocusIntent: CallbackAction<PreviousFocusIntent>(
      onInvoke: (_) {
        _gridFocusNode.requestFocus();
        return _gridFocusNode.previousFocus();
      },
    ),
    DirectionalFocusIntent: CallbackAction<DirectionalFocusIntent>(
      onInvoke: (intent) => _moveFocusedDay(_dayOffset(intent.direction)),
    ),
    _WeekEdgeIntent: CallbackAction<_WeekEdgeIntent>(
      onInvoke: (intent) => _moveToWeekEdge(end: intent.end),
    ),
    _ChangeMonthIntent: CallbackAction<_ChangeMonthIntent>(
      onInvoke: (intent) => _moveFocusedMonth(intent.months),
    ),
  };

  DateTime get _firstDay => DateUtils.dateOnly(widget.firstDate);
  DateTime get _lastDay => DateUtils.dateOnly(widget.lastDate);
  DateTime get _firstMonth => DateTime(_firstDay.year, _firstDay.month);
  DateTime get _lastMonth => DateTime(_lastDay.year, _lastDay.month);

  @override
  void initState() {
    super.initState();

    final initial = _clampDay(
      DateUtils.dateOnly(widget.initialDate ?? widget._currentDate),
    );
    _displayedMonth = DateTime(initial.year, initial.month);
    _selectedDay = initial;

    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _gridFocusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _gridFocusNode.dispose();
    super.dispose();
  }

  bool _isInRange(DateTime day) =>
      !day.isBefore(_firstDay) && !day.isAfter(_lastDay);

  DateTime _clampDay(DateTime day) {
    if (day.isBefore(_firstDay)) return _firstDay;
    if (day.isAfter(_lastDay)) return _lastDay;
    return day;
  }

  DateTime _clampMonth(DateTime month) {
    if (month.isBefore(_firstMonth)) return _firstMonth;
    if (month.isAfter(_lastMonth)) return _lastMonth;
    return month;
  }

  /// The day of [month] closest to [preferredDay], within the date range.
  DateTime _dayInMonth(DateTime month, int preferredDay) {
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    return _clampDay(
      DateTime(month.year, month.month, math.min(preferredDay, daysInMonth)),
    );
  }

  /// The day focused when the grid gains the focus: the selected day, today,
  /// or the first day of the month, if they are displayed.
  DateTime _defaultFocusedDay() {
    if (_selectedDay != null &&
        DateUtils.isSameMonth(_selectedDay, _displayedMonth)) {
      return _selectedDay!;
    }
    if (DateUtils.isSameMonth(widget._currentDate, _displayedMonth)) {
      return _dayInMonth(_displayedMonth, widget._currentDate.day);
    }
    return _dayInMonth(_displayedMonth, 1);
  }

  void _handleGridFocusChange(bool focused) {
    setState(() {
      if (!focused) {
        _focusedDay = null;
      } else if (_focusedDay == null ||
          !DateUtils.isSameMonth(_focusedDay, _displayedMonth)) {
        _focusedDay = _defaultFocusedDay();
      }
    });
  }

  int _dayOffset(TraversalDirection direction) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return switch (direction) {
      TraversalDirection.up => -DateTime.daysPerWeek,
      TraversalDirection.down => DateTime.daysPerWeek,
      TraversalDirection.left => rtl ? 1 : -1,
      TraversalDirection.right => rtl ? -1 : 1,
    };
  }

  void _focusDay(DateTime day) {
    final clamped = _clampDay(day);
    setState(() {
      _focusedDay = clamped;
      _displayedMonth = DateTime(clamped.year, clamped.month);
    });
  }

  void _moveFocusedDay(int days) {
    final from = _focusedDay ?? _defaultFocusedDay();
    _focusDay(DateUtils.addDaysToDate(from, days));
  }

  void _moveToWeekEdge({required bool end}) {
    final from = _focusedDay ?? _defaultFocusedDay();
    final firstDayOfWeek = MaterialLocalizations.of(context)
        .firstDayOfWeekIndex;
    final weekdayIndex =
        (from.weekday % DateTime.daysPerWeek -
            firstDayOfWeek +
            DateTime.daysPerWeek) %
        DateTime.daysPerWeek;
    _focusDay(
      DateUtils.addDaysToDate(
        from,
        end ? DateTime.daysPerWeek - 1 - weekdayIndex : -weekdayIndex,
      ),
    );
  }

  void _moveFocusedMonth(int months) {
    final from = _focusedDay ?? _defaultFocusedDay();
    final month = DateUtils.addMonthsToMonthDate(
      DateTime(from.year, from.month),
      months,
    );
    _focusDay(_dayInMonth(month, from.day));
  }

  void _showMonth(DateTime month) {
    setState(() {
      _displayedMonth = _clampMonth(DateTime(month.year, month.month));
    });
  }

  void _selectDay(DateTime day) {
    setState(() {
      _selectedDay = day;
      _focusedDay = day;
      _displayedMonth = DateTime(day.year, day.month);
    });
    widget.onDaySelected?.call(day);
  }

  /// Leaves the month and year selection and moves the focus to the grid.
  void _returnToDaySelection(DateTime month) {
    setState(() {
      _yearSelectionMode = false;
      _displayedMonth = _clampMonth(month);
      _focusedDay = _dayInMonth(
        _displayedMonth,
        (_selectedDay ?? widget._currentDate).day,
      );
    });
    _gridFocusNode.requestFocus();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (_yearSelectionMode &&
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _returnToDaySelection(_displayedMonth);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _buildTopbar() {
    final localizations = MaterialLocalizations.of(context);
    final previousMonth = DateUtils.addMonthsToMonthDate(_displayedMonth, -1);
    final nextMonth = DateUtils.addMonthsToMonthDate(_displayedMonth, 1);
    // The full month name does not fit the top bar: show it abbreviated, and
    // announce it in full.
    final localeName = Localizations.localeOf(context).toString();
    final shortMonthYear = DateFormat.yMMM(
      DateFormat.localeExists(localeName) ? localeName : null,
    ).format(_displayedMonth);
    final monthYear = localizations.formatMonthYear(_displayedMonth);

    return Row(
      children: [
        // Kept in the tree, so that the toggle keeps the focus when the
        // month and year selection opens.
        Visibility(
          visible: !_yearSelectionMode,
          child: YaruIconButton(
            tooltip: localizations.previousMonthTooltip,
            onPressed: previousMonth.isBefore(_firstMonth)
                ? null
                : () => _showMonth(previousMonth),
            icon: Icon(
              YaruIcons.pan_start,
              semanticLabel:
                  widget.previousMonthSemanticLabel ??
                  localizations.previousMonthTooltip,
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: OutlinedButton(
              onPressed: () => _yearSelectionMode
                  ? _returnToDaySelection(_displayedMonth)
                  : setState(() => _yearSelectionMode = true),
              // Merged into the button's semantics node.
              child: Semantics(
                expanded: _yearSelectionMode,
                label: monthYear,
                hint:
                    widget.monthYearToggleSemanticLabel ??
                    localizations.selectYearSemanticsLabel,
                child: ExcludeSemantics(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          shortMonthYear,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 5),
                      _yearSelectionMode
                          ? const Icon(YaruIcons.pan_up)
                          : const Icon(YaruIcons.pan_down),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        // Kept in the tree, so that the toggle keeps the focus when the
        // month and year selection opens.
        Visibility(
          visible: !_yearSelectionMode,
          child: YaruIconButton(
            tooltip: localizations.nextMonthTooltip,
            onPressed: nextMonth.isAfter(_lastMonth)
                ? null
                : () => _showMonth(nextMonth),
            icon: Icon(
              YaruIcons.pan_end,
              semanticLabel:
                  widget.nextMonthSemanticLabel ??
                  localizations.nextMonthTooltip,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMonthYearSelection() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Expanded(
          child: _YaruMonthPicker(
            displayedMonth: _displayedMonth,
            currentDate: widget._currentDate,
            firstMonth: _firstMonth,
            lastMonth: _lastMonth,
            previousSemanticLabel:
                widget.previousMonthsSemanticLabel ?? 'Previous months',
            nextSemanticLabel: widget.nextMonthsSemanticLabel ?? 'Next months',
            currentSemanticLabel: widget.currentMonthSemanticLabel ?? 'Current',
            onMonthSelected: (month) =>
                _returnToDaySelection(DateTime(_displayedMonth.year, month)),
          ),
        ),
        Expanded(
          child: _YaruYearPicker(
            displayedMonth: _displayedMonth,
            currentDate: widget._currentDate,
            firstMonth: _firstMonth,
            lastMonth: _lastMonth,
            previousSemanticLabel:
                widget.previousYearsSemanticLabel ?? 'Previous years',
            nextSemanticLabel: widget.nextYearsSemanticLabel ?? 'Next years',
            currentSemanticLabel: widget.currentYearSemanticLabel ?? 'Current',
            onYearSelected: (year) =>
                _returnToDaySelection(DateTime(year, _displayedMonth.month)),
          ),
        ),
      ],
    );
  }

  Widget _buildDaySelection() {
    final gridFocused = _gridFocusNode.hasFocus;

    return FocusableActionDetector(
      focusNode: _gridFocusNode,
      shortcuts: _gridShortcuts,
      actions: _gridActions,
      onFocusChange: _handleGridFocusChange,
      child: YaruMonthGrid(
        displayedMonth: _displayedMonth,
        dayItemBuilder: (day) {
          final enabled = _isInRange(day);
          return _YaruDayButton(
            key: ValueKey(day),
            day: day,
            today: DateUtils.isSameDay(day, widget._currentDate),
            selected: DateUtils.isSameDay(day, _selectedDay),
            currentMonth: DateUtils.isSameMonth(day, _displayedMonth),
            focused: gridFocused && DateUtils.isSameDay(day, _focusedDay),
            onTap: enabled ? () => _selectDay(day) : null,
          );
        },
        dayHeaderBuilder: (i) => _YaruDayHeader(index: i),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
      1.0,
      _kMaxPickerScale,
    );

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _handleKeyEvent,
      child: SizedBox(
        width: _kPickerWidth * scale,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildTopbar(),
            const SizedBox(height: 10),
            SizedBox(
              height: _kGridHeight * scale,
              child: _yearSelectionMode
                  ? _buildMonthYearSelection()
                  : _buildDaySelection(),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekEdgeIntent extends Intent {
  const _WeekEdgeIntent({required this.end});

  final bool end;
}

class _ChangeMonthIntent extends Intent {
  const _ChangeMonthIntent(this.months);

  final int months;
}

class _YaruDayHeader extends StatelessWidget {
  const _YaruDayHeader({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(1.5),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colorScheme.onSurface.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(4.0),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(localizations.narrowWeekdays[index]),
          ),
        ),
      ),
    );
  }
}

class _YaruDayButton extends StatefulWidget {
  const _YaruDayButton({
    super.key,
    required this.day,
    required this.today,
    required this.selected,
    required this.currentMonth,
    required this.focused,
    this.onTap,
  });

  final DateTime day;

  final bool today;
  final bool selected;
  final bool currentMonth;

  /// Whether this day should hold the focus.
  final bool focused;

  final VoidCallback? onTap;

  @override
  State<_YaruDayButton> createState() => _YaruDayButtonState();
}

class _YaruDayButtonState extends State<_YaruDayButton> {
  // Days are not tab stops: the grid is, and moves the focus between days.
  late final FocusNode _focusNode = FocusNode(
    skipTraversal: true,
    debugLabel: 'Day ${widget.day}',
  );

  @override
  void initState() {
    super.initState();
    _maybeRequestFocus();
  }

  @override
  void didUpdateWidget(_YaruDayButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _maybeRequestFocus();
  }

  void _maybeRequestFocus() {
    if (widget.focused && !_focusNode.hasPrimaryFocus) {
      _focusNode.requestFocus();
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final localizations = MaterialLocalizations.of(context);
    final enabled = widget.onTap != null;

    final Color color;
    final Color background;
    if (widget.selected) {
      color = colorScheme.onPrimary;
      background = colorScheme.primary;
    } else {
      color = colorScheme.onSurface.withValues(
        alpha: !enabled
            ? _kDisabledAlpha
            : widget.currentMonth
            ? 1
            : _kOutOfMonthAlpha,
      );
      background = widget.today
          ? colorScheme.onSurface.withValues(alpha: 0.1)
          : colorScheme.surface.withValues(alpha: 0);
    }

    final label = StringBuffer(localizations.formatFullDate(widget.day));
    if (widget.today) {
      label.write(', ${localizations.currentDateLabel}');
    }

    return Padding(
      padding: const EdgeInsets.all(1.5),
      child: YaruFocusBorder(
        borderRadius: BorderRadius.circular(100),
        child: Material(
          shape: const CircleBorder(),
          color: background,
          child: InkWell(
            focusNode: _focusNode,
            canRequestFocus: enabled,
            customBorder: const CircleBorder(),
            onTap: widget.onTap,
            child: Semantics(
              button: true,
              selected: widget.selected,
              enabled: enabled,
              label: label.toString(),
              child: Center(
                child: ExcludeSemantics(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      localizations.formatDecimal(widget.day.day),
                      style: TextStyle(color: color),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _YaruMonthPicker extends StatefulWidget {
  const _YaruMonthPicker({
    required this.displayedMonth,
    required this.currentDate,
    required this.firstMonth,
    required this.lastMonth,
    required this.previousSemanticLabel,
    required this.nextSemanticLabel,
    required this.currentSemanticLabel,
    required this.onMonthSelected,
  });

  final DateTime displayedMonth;
  final DateTime currentDate;
  final DateTime firstMonth;
  final DateTime lastMonth;
  final String previousSemanticLabel;
  final String nextSemanticLabel;
  final String currentSemanticLabel;
  final ValueChanged<int> onMonthSelected;

  @override
  State<_YaruMonthPicker> createState() => _YaruMonthPickerState();
}

class _YaruMonthPickerState extends State<_YaruMonthPicker> {
  late final PageController _controller = PageController(
    viewportFraction: .2,
    initialPage: widget.displayedMonth.month - 1,
    keepPage: false,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localeName = Localizations.localeOf(context).toString();
    final format = DateFormat.LLLL(
      DateFormat.localeExists(localeName) ? localeName : null,
    );
    final year = widget.displayedMonth.year;

    return _YaruMonthYearPicker(
      controller: _controller,
      itemCount: DateTime.monthsPerYear,
      previousSemanticLabel: widget.previousSemanticLabel,
      nextSemanticLabel: widget.nextSemanticLabel,
      itemBuilder: (context, index) {
        final month = DateTime(year, index + 1);
        final current = DateUtils.isSameMonth(month, widget.currentDate);
        final name = format.format(month);
        final enabled =
            !month.isBefore(widget.firstMonth) &&
            !month.isAfter(widget.lastMonth);
        return _YaruMonthYearPickerItem(
          today: current,
          selected: DateUtils.isSameMonth(month, widget.displayedMonth),
          semanticLabel: current
              ? '$name, ${widget.currentSemanticLabel}'
              : name,
          onTap: enabled ? () => widget.onMonthSelected(index + 1) : null,
          child: Text(name),
        );
      },
    );
  }
}

class _YaruYearPicker extends StatefulWidget {
  const _YaruYearPicker({
    required this.displayedMonth,
    required this.currentDate,
    required this.firstMonth,
    required this.lastMonth,
    required this.previousSemanticLabel,
    required this.nextSemanticLabel,
    required this.currentSemanticLabel,
    required this.onYearSelected,
  });

  final DateTime displayedMonth;
  final DateTime currentDate;
  final DateTime firstMonth;
  final DateTime lastMonth;
  final String previousSemanticLabel;
  final String nextSemanticLabel;
  final String currentSemanticLabel;
  final ValueChanged<int> onYearSelected;

  @override
  State<_YaruYearPicker> createState() => _YaruYearPickerState();
}

class _YaruYearPickerState extends State<_YaruYearPicker> {
  late final PageController _controller = PageController(
    viewportFraction: .2,
    initialPage: widget.displayedMonth.year - widget.firstMonth.year,
    keepPage: false,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final firstYear = widget.firstMonth.year;

    return _YaruMonthYearPicker(
      controller: _controller,
      itemCount: widget.lastMonth.year - firstYear + 1,
      previousSemanticLabel: widget.previousSemanticLabel,
      nextSemanticLabel: widget.nextSemanticLabel,
      itemBuilder: (context, index) {
        final year = firstYear + index;
        final current = widget.currentDate.year == year;
        final name = localizations.formatYear(DateTime(year));
        return _YaruMonthYearPickerItem(
          today: current,
          selected: widget.displayedMonth.year == year,
          semanticLabel: current
              ? '$name, ${widget.currentSemanticLabel}'
              : name,
          onTap: () => widget.onYearSelected(year),
          child: Text(name),
        );
      },
    );
  }
}

class _YaruMonthYearPicker extends StatelessWidget {
  const _YaruMonthYearPicker({
    required this.controller,
    required this.itemCount,
    required this.itemBuilder,
    required this.previousSemanticLabel,
    required this.nextSemanticLabel,
  });

  final PageController controller;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final String previousSemanticLabel;
  final String nextSemanticLabel;

  int get _page => controller.hasClients && controller.position.haveDimensions
      ? controller.page!.round()
      : controller.initialPage;

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, child) {
          final page = _page;
          return Column(
            children: [
              _YaruMonthYearPickerItem(
                semanticLabel: previousSemanticLabel,
                onTap: page > 0 ? () => controller.jumpToPage(page - 1) : null,
                child: const Icon(YaruIcons.pan_up),
              ),
              child!,
              _YaruMonthYearPickerItem(
                semanticLabel: nextSemanticLabel,
                onTap: page < itemCount - 1
                    ? () => controller.jumpToPage(page + 1)
                    : null,
                child: const Icon(YaruIcons.pan_down),
              ),
            ],
          );
        },
        child: Expanded(
          child: PageView.builder(
            pageSnapping: false,
            controller: controller,
            scrollDirection: Axis.vertical,
            physics: const BouncingScrollPhysics(),
            itemCount: itemCount,
            itemBuilder: itemBuilder,
          ),
        ),
      ),
    );
  }
}

class _YaruMonthYearPickerItem extends StatelessWidget {
  const _YaruMonthYearPickerItem({
    required this.child,
    required this.semanticLabel,
    this.today = false,
    this.selected = false,
    required this.onTap,
  });

  final Widget child;
  final String semanticLabel;

  final bool today;
  final bool selected;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;

    final Color color;
    if (selected) {
      color = colorScheme.onPrimary;
    } else {
      color = colorScheme.onSurface.withValues(
        alpha: enabled ? 1 : _kDisabledAlpha,
      );
    }

    final Color? background;
    if (selected) {
      background = colorScheme.primary;
    } else if (today) {
      background = colorScheme.onSurface.withValues(alpha: 0.1);
    } else {
      background = null;
    }

    return Material(
      color: background,
      child: InkWell(
        onTap: onTap,
        child: Semantics(
          button: true,
          selected: selected,
          enabled: enabled,
          label: semanticLabel,
          child: Center(
            child: ExcludeSemantics(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: IconTheme.merge(
                  data: IconThemeData(color: color),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(color: color),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

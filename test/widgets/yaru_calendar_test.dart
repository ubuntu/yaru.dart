import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yaru/yaru.dart';

import '../yaru_golden_tester.dart';

void main() {
  group('YaruMonthGrid', () {
    for (final firstDayOfWeek in [0, 1]) {
      testWidgets(
        'orders headers and days with week starting $firstDayOfWeek',
        (tester) async {
          final headers = <int>[];
          final days = <DateTime>[];
          await tester.pumpWidget(
            MaterialApp(
              home: Localizations(
                locale: const Locale('en'),
                delegates: [
                  _MaterialLocalizationsDelegate(firstDayOfWeek),
                  DefaultWidgetsLocalizations.delegate,
                ],
                child: Center(
                  child: SizedBox(
                    width: 280,
                    height: 280,
                    child: YaruMonthGrid(
                      displayedMonth: DateTime(2024, 2),
                      dayHeaderBuilder: (index) {
                        headers.add(index);
                        return Text('header $index');
                      },
                      dayItemBuilder: (day) {
                        days.add(day);
                        return Text('$day', key: ValueKey(day));
                      },
                    ),
                  ),
                ),
              ),
            ),
          );

          await tester.pumpAndSettle();
          expect(headers, List.generate(7, (i) => (firstDayOfWeek + i) % 7));
          final firstDay = DateTime(2024, 1, firstDayOfWeek == 0 ? 28 : 29);
          expect(
            days,
            List.generate(42, (i) => firstDay.add(Duration(days: i))),
          );
          expect(find.byKey(ValueKey(DateTime(2024, 2, 29))), findsOneWidget);
          expect(find.byKey(ValueKey(days.last)), findsOneWidget);
          expect(
            tester.getSize(find.byKey(ValueKey(days.first))),
            const Size(40, 40),
          );
          expect(
            tester.getTopLeft(find.byKey(ValueKey(days.first))).dy,
            tester.getTopLeft(find.text('header $firstDayOfWeek')).dy + 40,
          );
        },
      );
    }

    testWidgets('uses six rows when weekday headers are omitted', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 280,
              height: 240,
              child: YaruMonthGrid(
                displayedMonth: DateTime(2024, 9),
                dayItemBuilder: (day) => Text('$day', key: ValueKey(day)),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(Text), findsNWidgets(42));
      expect(
        tester.getTopLeft(find.byKey(ValueKey(DateTime(2024, 9, 1)))),
        tester.getTopLeft(find.byType(YaruMonthGrid)),
      );
      expect(
        tester.getSize(find.byKey(ValueKey(DateTime(2024, 10, 12)))),
        const Size(40, 40),
      );
    });
  });

  group('YaruDayPicker', () {
    testWidgets('uses currentDate when initialDate is omitted', (tester) async {
      await tester.pumpScaffold(
        YaruDayPicker(
          currentDate: DateTime(2024, 5, 15),
          firstDate: DateTime(2023),
          lastDate: DateTime(2025),
        ),
      );

      expect(find.text('May 2024'), findsOneWidget);
    });

    for (final theme in [ThemeData(), yaruLight]) {
      for (final textScale in [1.0, 2.0]) {
        testWidgets(
          'header fits with ${theme == yaruLight ? 'Yaru' : 'Material'} theme '
          'and text scale $textScale',
          (tester) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: theme,
                home: Scaffold(
                  body: MediaQuery(
                    data: MediaQueryData(
                      textScaler: TextScaler.linear(textScale),
                    ),
                    child: YaruDayPicker(
                      initialDate: DateTime(2024, 9, 15),
                      firstDate: DateTime(2023),
                      lastDate: DateTime(2025),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(find.text('Sep 2024'), findsOneWidget);

            await tester.tap(find.byTooltip('Next month'));
            await tester.pumpAndSettle();
            expect(find.text('Oct 2024'), findsOneWidget);
            expect(tester.takeException(), isNull);

            await tester.tap(find.text('Oct 2024'));
            await tester.pumpAndSettle();
            expect(find.byType(PageView), findsNWidgets(2));
            expect(tester.takeException(), isNull);

            await tester.tap(find.text('Oct 2024'));
            await tester.pumpAndSettle();
            expect(find.byType(YaruMonthGrid), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    Future<void> pumpPicker(
      WidgetTester tester, {
      DateTime? initialDate,
      DateTimeCallback? onDaySelected,
    }) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: YaruDayPicker(
            initialDate: initialDate,
            firstDate: DateTime(2023, 3, 10),
            lastDate: DateTime(2025, 10, 20),
            onDaySelected: onDaySelected,
          ),
        ),
      ),
    );

    for (final (initial, label) in [
      (DateTime(2022), 'Mar 2023'),
      (DateTime(2026), 'Oct 2025'),
    ]) {
      testWidgets('clamps initial date $initial to the date range', (
        tester,
      ) async {
        final selections = <DateTime>[];
        await pumpPicker(
          tester,
          initialDate: initial,
          onDaySelected: selections.add,
        );
        expect(find.text(label), findsOneWidget);
        expect(selections, isEmpty);
      });
    }

    for (final theme in [yaruLight, yaruDark]) {
      testWidgets('shows the month and year without truncation with '
          '${theme.brightness.name} theme', (tester) async {
        // Measure with the real fonts rather than the test font.
        await _loadYaruFonts();
        for (var month = 1; month <= DateTime.monthsPerYear; month++) {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: YaruDayPicker(
                  key: ValueKey(month),
                  initialDate: DateTime(2026, month, 1),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2030),
                ),
              ),
            ),
          );
          final label = find.descendant(
            of: find.byType(OutlinedButton),
            matching: find.byType(Text),
          );
          final paragraph = tester.renderObject<RenderParagraph>(label);
          expect(
            paragraph.didExceedMaxLines,
            isFalse,
            reason: tester.widget<Text>(label).data,
          );
        }
      });
    }

    testWidgets('navigates months across year boundaries without selecting', (
      tester,
    ) async {
      final selections = <DateTime>[];
      await pumpPicker(
        tester,
        initialDate: DateTime(2024, 12, 15),
        onDaySelected: selections.add,
      );
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      expect(find.text('Jan 2025'), findsOneWidget);
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      expect(find.text('Dec 2024'), findsOneWidget);
      expect(selections, isEmpty);
    });

    testWidgets(
      'selects a day and navigates when selecting an adjacent month',
      (tester) async {
        final selections = <DateTime>[];
        await pumpPicker(
          tester,
          initialDate: DateTime(2024, 5, 10),
          onDaySelected: selections.add,
        );
        await tester.tap(find.text('15'));
        await tester.pumpAndSettle();
        expect(selections, [DateTime(2024, 5, 15)]);
        await tester.tap(find.text('30').first);
        await tester.pumpAndSettle();
        expect(selections, [DateTime(2024, 5, 15), DateTime(2024, 4, 30)]);
        expect(find.text('Apr 2024'), findsOneWidget);
      },
    );

    testWidgets('picking a month or a year returns to day selection', (
      tester,
    ) async {
      final selections = <DateTime>[];
      await pumpPicker(
        tester,
        initialDate: DateTime(2024, 5, 15),
        onDaySelected: selections.add,
      );
      await tester.tap(find.text('May 2024'));
      await tester.pumpAndSettle();
      expect(find.byType(YaruMonthGrid), findsNothing);
      expect(find.byTooltip('Next month'), findsNothing);
      expect(find.byType(PageView), findsNWidgets(2));

      await tester.tap(find.text('June'));
      await tester.pumpAndSettle();
      expect(find.byType(PageView), findsNothing);
      expect(find.byType(YaruMonthGrid), findsOneWidget);
      expect(find.text('Jun 2024'), findsOneWidget);

      await tester.tap(find.text('Jun 2024'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2025'));
      await tester.pumpAndSettle();
      expect(find.byType(YaruMonthGrid), findsOneWidget);
      expect(find.text('Jun 2025'), findsOneWidget);
      expect(selections, isEmpty);

      await tester.tap(find.text('15'));
      expect(selections, [DateTime(2025, 6, 15)]);
    });

    testWidgets('month and year arrows stop at their page boundaries', (
      tester,
    ) async {
      await pumpPicker(tester, initialDate: DateTime(2024, 12, 15));
      await tester.tap(find.text('Dec 2024'));
      await tester.pumpAndSettle();
      final monthController = tester
          .widget<PageView>(find.byType(PageView).first)
          .controller!;
      final yearController = tester
          .widget<PageView>(find.byType(PageView).last)
          .controller!;

      expect(monthController.page, 11);
      expect(yearController.page, 1);
      await tester.tap(find.byIcon(YaruIcons.pan_down).first);
      await tester.tap(find.byIcon(YaruIcons.pan_down).last);
      await tester.pumpAndSettle();
      expect(monthController.page, 11);
      expect(yearController.page, 2);
      await tester.tap(find.byIcon(YaruIcons.pan_down).last);
      await tester.pumpAndSettle();
      expect(yearController.page, 2);

      // The first up icon is the toggle in the top bar.
      await tester.tap(find.byIcon(YaruIcons.pan_up).at(1));
      await tester.tap(find.byIcon(YaruIcons.pan_up).last);
      await tester.pumpAndSettle();
      expect(monthController.page, 10);
      expect(yearController.page, 1);

      for (var i = 0; i < 12; i++) {
        await tester.tap(find.byIcon(YaruIcons.pan_up).at(1));
        await tester.tap(find.byIcon(YaruIcons.pan_up).last);
        await tester.pumpAndSettle();
      }
      expect(monthController.page, 0);
      expect(yearController.page, 0);
      expect(find.text('Dec 2024'), findsOneWidget);
    });

    testWidgets(
      'golden images',
      (tester) async {
        await _loadYaruFonts();

        final variant = goldenVariant.currentValue!;
        final (:initialDate, :monthYearSelection, :hovered, :focused) =
            variant.value!;

        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpScaffold(
          YaruDayPicker(
            initialDate: initialDate,
            currentDate: DateTime(2025, 6, 15),
            firstDate: DateTime(2023),
            lastDate: DateTime(2026, 12, 31),
            autofocus: focused,
          ),
          themeMode: variant.themeMode,
          size: const Size(240, 280),
        );
        await tester.pumpAndSettle();

        if (monthYearSelection) {
          await tester.tap(find.byType(OutlinedButton));
          await tester.pumpAndSettle();
          expect(find.byType(PageView), findsNWidgets(2));
        }
        if (hovered) {
          await tester.hover(find.text('20'));
          await tester.pumpAndSettle();
        }

        await expectLater(
          find.byType(YaruDayPicker),
          matchesGoldenFile('goldens/yaru_calendar-${variant.label}.png'),
        );
      },
      variant: goldenVariant,
      tags: 'golden',
    );
  });

  group('YaruDayPicker accessibility', () {
    // A Thursday, so that the week of October 15, 2026 spans two months.
    final today = DateTime(2026, 10, 15);

    Future<void> pumpPicker(
      WidgetTester tester, {
      DateTime? initialDate,
      DateTime? firstDate,
      DateTime? lastDate,
      DateTimeCallback? onDaySelected,
      ThemeData? theme,
      Locale? locale,
      double textScale = 1,
    }) => tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
            child: Column(
              children: [
                TextButton(onPressed: () {}, child: const Text('before')),
                Localizations(
                  locale: locale ?? const Locale('en', 'US'),
                  delegates: const [
                    _AnyLocaleMaterialLocalizationsDelegate(),
                    _AnyLocaleWidgetsLocalizationsDelegate(),
                  ],
                  child: YaruDayPicker(
                    initialDate: initialDate,
                    currentDate: today,
                    firstDate: firstDate ?? DateTime(2020),
                    lastDate: lastDate ?? DateTime(2030, 12, 31),
                    onDaySelected: onDaySelected,
                  ),
                ),
                TextButton(onPressed: () {}, child: const Text('after')),
              ],
            ),
          ),
        ),
      ),
    );

    String? primaryFocusLabel() =>
        FocusManager.instance.primaryFocus?.debugLabel;

    String dayFocusLabel(DateTime day) => 'Day $day';

    Future<void> tabToGrid(WidgetTester tester) async {
      Focus.of(tester.element(find.text('before'))).requestFocus();
      await tester.pump();
      // Through the enabled controls of the top bar, then the grid.
      for (var i = 0; i < 4; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        if (primaryFocusLabel()?.startsWith('Day ') ?? false) break;
      }
    }

    testWidgets('labels the controls', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpPicker(tester, initialDate: DateTime(2026, 10, 15));

      for (final label in ['Previous month', 'Next month']) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(
            label: label,
            tooltip: label,
            isButton: true,
            hasEnabledState: true,
            isEnabled: true,
            isFocusable: true,
            hasTapAction: true,
            hasFocusAction: true,
          ),
        );
      }
      // Shown abbreviated, announced in full.
      expect(find.text('Oct 2026'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('October 2026')),
        isSemantics(
          label: 'October 2026',
          hint: 'Select year',
          isButton: true,
          hasExpandedState: true,
          isExpanded: false,
          hasTapAction: true,
        ),
      );

      await tester.tap(find.text('Oct 2026'));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.bySemanticsLabel('October 2026')),
        isSemantics(isExpanded: true, hasTapAction: true),
      );
      for (final label in [
        'Previous months',
        'Next months',
        'Previous years',
        'Next years',
      ]) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(label: label, isButton: true, hasTapAction: true),
          reason: label,
        );
      }
      handle.dispose();
    });

    testWidgets('announces days with their full date and today', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpPicker(
        tester,
        initialDate: DateTime(2026, 10, 20),
        firstDate: DateTime(2026, 9, 29),
      );

      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Thursday, October 15, 2026, Today'),
        ),
        isSemantics(isButton: true, isSelected: false, isEnabled: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Tuesday, October 20, 2026')),
        isSemantics(isButton: true, isSelected: true, hasTapAction: true),
      );
      // Out-of-month days tell their month.
      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Wednesday, September 30, 2026'),
        ),
        isSemantics(isEnabled: true, hasTapAction: true),
      );
      // Days before firstDate are disabled.
      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Monday, September 28, 2026'),
        ),
        isSemantics(isEnabled: false, hasTapAction: false),
      );
      handle.dispose();
    });

    testWidgets('marks the current month and year', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpPicker(tester, initialDate: DateTime(2026, 10, 20));
      await tester.tap(find.text('Oct 2026'));
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(find.bySemanticsLabel('October, Current')),
        isSemantics(isSelected: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('2026, Current')),
        isSemantics(isSelected: true),
      );
      handle.dispose();
    });

    testWidgets('highlights today only in its own month and year', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpPicker(tester, initialDate: DateTime(2026, 10, 20));
      expect(find.bySemanticsLabel(RegExp('Today')), findsOneWidget);

      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      expect(find.text('Sep 2026'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Today')), findsNothing);

      await tester.tap(find.text('Sep 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2025'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sep 2025'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Current')), findsOneWidget);
      expect(find.bySemanticsLabel('October, Current'), findsNothing);
      expect(find.bySemanticsLabel('2026, Current'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the day grid is a single tab stop', (tester) async {
      await pumpPicker(tester, initialDate: DateTime(2026, 10, 20));
      await tabToGrid(tester);
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2026, 10, 20)));

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        Focus.of(tester.element(find.text('after'))).hasPrimaryFocus,
        isTrue,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      await tester.pump();
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2026, 10, 20)));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      await tester.pump();
      expect(
        tester.widget<YaruIconButton>(find.byType(YaruIconButton).last).tooltip,
        'Next month',
      );
      expect(primaryFocusLabel(), isNot(startsWith('Day')));
    });

    testWidgets('enters the grid on today without a selection in view', (
      tester,
    ) async {
      await pumpPicker(tester, initialDate: DateTime(2026, 9, 3));
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      await tabToGrid(tester);
      expect(primaryFocusLabel(), dayFocusLabel(today));
    });

    testWidgets('moves the focus with the keyboard', (tester) async {
      final selections = <DateTime>[];
      await pumpPicker(
        tester,
        initialDate: DateTime(2026, 10, 15),
        onDaySelected: selections.add,
      );
      await tabToGrid(tester);

      Future<void> press(
        LogicalKeyboardKey key,
        DateTime expected, {
        bool shift = false,
      }) async {
        if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
        await tester.sendKeyEvent(key);
        if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
        await tester.pumpAndSettle();
        expect(primaryFocusLabel(), dayFocusLabel(expected), reason: '$key');
      }

      await press(LogicalKeyboardKey.arrowRight, DateTime(2026, 10, 16));
      await press(LogicalKeyboardKey.arrowLeft, DateTime(2026, 10, 15));
      await press(LogicalKeyboardKey.arrowDown, DateTime(2026, 10, 22));
      await press(LogicalKeyboardKey.arrowUp, DateTime(2026, 10, 15));
      // Weeks start on Sunday with the default localizations.
      await press(LogicalKeyboardKey.home, DateTime(2026, 10, 11));
      await press(LogicalKeyboardKey.end, DateTime(2026, 10, 17));
      await press(LogicalKeyboardKey.pageDown, DateTime(2026, 11, 17));
      expect(find.text('Nov 2026'), findsOneWidget);
      await press(LogicalKeyboardKey.pageUp, DateTime(2026, 10, 17));
      await press(
        LogicalKeyboardKey.pageDown,
        DateTime(2027, 10, 17),
        shift: true,
      );
      expect(find.text('Oct 2027'), findsOneWidget);
      await press(
        LogicalKeyboardKey.pageUp,
        DateTime(2026, 10, 17),
        shift: true,
      );

      // Crossing into the previous month shows it.
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
      }
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2026, 9, 26)));
      expect(find.text('Sep 2026'), findsOneWidget);
      expect(selections, isEmpty);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(selections, [DateTime(2026, 9, 26)]);
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2026, 9, 26)));
    });

    testWidgets('reverses left and right arrows in RTL', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: YaruDayPicker(
                initialDate: DateTime(2026, 10, 15),
                currentDate: today,
                firstDate: DateTime(2020),
                lastDate: DateTime(2030),
                autofocus: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2026, 10, 15)));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2026, 10, 14)));
    });

    testWidgets('keyboard moves stay within the date range', (tester) async {
      await pumpPicker(
        tester,
        initialDate: DateTime(2026, 10, 15),
        firstDate: DateTime(2026, 10, 13),
        lastDate: DateTime(2026, 10, 24),
      );
      await tabToGrid(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await tester.pumpAndSettle();
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2026, 10, 13)));
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pumpAndSettle();
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2026, 10, 13)));
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2026, 10, 24)));
      expect(find.text('Oct 2026'), findsOneWidget);
    });

    testWidgets('selecting an out-of-month day keeps the focus on it', (
      tester,
    ) async {
      await pumpPicker(tester, initialDate: DateTime(2026, 10, 15));
      await tabToGrid(tester);
      // October 1, 2026 is a Thursday: September 29 is three days before.
      for (var i = 0; i < 2; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
      }
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2026, 10, 1)));
      for (var i = 0; i < 2; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
      }
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2026, 9, 29)));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(find.text('Sep 2026'), findsOneWidget);
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2026, 9, 29)));
    });

    testWidgets('picking a month or a year focuses the day grid', (
      tester,
    ) async {
      await pumpPicker(tester, initialDate: DateTime(2026, 10, 20));
      await tester.tap(find.text('Oct 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('November'));
      await tester.pumpAndSettle();
      expect(find.text('Nov 2026'), findsOneWidget);
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2026, 11, 20)));

      await tester.tap(find.text('Nov 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2027'));
      await tester.pumpAndSettle();
      expect(find.text('Nov 2027'), findsOneWidget);
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2027, 11, 20)));
    });

    testWidgets('escape leaves the month and year selection', (tester) async {
      await pumpPicker(tester, initialDate: DateTime(2026, 10, 20));
      Focus.of(tester.element(find.text('Oct 2026'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(YaruMonthGrid), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(YaruMonthGrid), findsOneWidget);
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2026, 10, 20)));
    });

    testWidgets('disables controls and days outside of the date range', (
      tester,
    ) async {
      final selections = <DateTime>[];
      await pumpPicker(
        tester,
        initialDate: DateTime(2026, 10, 20),
        firstDate: DateTime(2026, 10, 10),
        lastDate: DateTime(2026, 10, 25),
        onDaySelected: selections.add,
      );
      for (final tooltip in ['Previous month', 'Next month']) {
        expect(
          tester
              .widget<IconButton>(
                find.ancestor(
                  of: find.byTooltip(tooltip),
                  matching: find.byType(IconButton),
                ),
              )
              .onPressed,
          isNull,
        );
      }
      await tester.tap(find.text('5').first);
      await tester.tap(find.text('26'));
      await tester.pumpAndSettle();
      expect(selections, isEmpty);

      await tester.tap(find.text('Oct 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('September'));
      await tester.pumpAndSettle();
      expect(find.byType(YaruMonthGrid), findsNothing);
    });

    testWidgets('clamps the displayed month when picking a year', (
      tester,
    ) async {
      await pumpPicker(
        tester,
        initialDate: DateTime(2026, 11, 20),
        lastDate: DateTime(2027, 3, 15),
      );
      await tester.tap(find.text('Nov 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2027'));
      await tester.pumpAndSettle();
      expect(find.text('Mar 2027'), findsOneWidget);
      expect(primaryFocusLabel(), dayFocusLabel(DateTime(2027, 3, 15)));
    });

    testWidgets('uses the widget locale for month names', (tester) async {
      await initializeDateFormatting('fr');
      await pumpPicker(
        tester,
        initialDate: DateTime(2026, 10, 20),
        locale: const Locale('fr'),
      );
      await tester.tap(find.byType(OutlinedButton));
      await tester.pumpAndSettle();
      expect(find.text('octobre'), findsOneWidget);
      expect(find.text('October'), findsNothing);
    });

    for (final theme in [yaruLight, yaruDark]) {
      testWidgets('out-of-month days meet the text contrast ratio with '
          '${theme.brightness.name} theme', (tester) async {
        await pumpPicker(
          tester,
          initialDate: DateTime(2026, 10, 1),
          theme: theme,
        );
        final background = theme.colorScheme.surface;

        double contrastOf(String text) {
          final color = tester
              .widget<Text>(find.text(text).first)
              .style!
              .color!;
          return _contrastRatio(
            Color.alphaBlend(color, background),
            background,
          );
        }

        // September 30, before the first of October.
        expect(contrastOf('30'), greaterThanOrEqualTo(4.5));
        // Today, the 15th, and the selected day, the 1st.
        expect(contrastOf('15'), greaterThanOrEqualTo(4.5));
        // November 7, after the end of October.
        expect(contrastOf('7'), greaterThanOrEqualTo(4.5));
        expect(
          contrastOf('30'),
          lessThan(contrastOf('20')),
          reason: 'out-of-month days are dimmed',
        );
      });
    }

    for (final textScale in [2.0, 3.0]) {
      testWidgets('lays out with text scale $textScale', (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(800, 1000);
        await pumpPicker(
          tester,
          initialDate: DateTime(2026, 10, 20),
          textScale: textScale,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('31'), findsWidgets);

        await tester.tap(find.byType(OutlinedButton));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });
}

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

class _AnyLocaleMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _AnyLocaleMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      DefaultMaterialLocalizations.load(locale);

  @override
  bool shouldReload(_AnyLocaleMaterialLocalizationsDelegate old) => false;
}

class _AnyLocaleWidgetsLocalizationsDelegate
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const _AnyLocaleWidgetsLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      DefaultWidgetsLocalizations.load(locale);

  @override
  bool shouldReload(_AnyLocaleWidgetsLocalizationsDelegate old) => false;
}

/// Yaru references package-qualified font families, while the font manifest
/// of this package's own tests registers them without the package prefix.
Future<void> _loadYaruFonts() async {
  final textFont = FontLoader('packages/yaru/Ubuntu')
    ..addFont(rootBundle.load('assets/fonts/Ubuntu-R.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Ubuntu-M.ttf'));
  final iconFont = FontLoader('packages/yaru/YaruIcons')
    ..addFont(rootBundle.load('assets/yaru_icons.otf'));
  await textFont.load();
  await iconFont.load();
}

final goldenVariant = ValueVariant({
  ...goldenThemeVariants('days', (
    initialDate: DateTime(2024, 5, 10),
    monthYearSelection: false,
    hovered: false,
    focused: false,
  )),
  ...goldenThemeVariants('leap-february', (
    initialDate: DateTime(2024, 2, 29),
    monthYearSelection: false,
    hovered: false,
    focused: false,
  )),
  ...goldenThemeVariants('six-week-month', (
    initialDate: DateTime(2024, 3, 31),
    monthYearSelection: false,
    hovered: false,
    focused: false,
  )),
  ...goldenThemeVariants('day-hovered', (
    initialDate: DateTime(2024, 5, 10),
    monthYearSelection: false,
    hovered: true,
    focused: false,
  )),
  ...goldenThemeVariants('day-focused', (
    initialDate: DateTime(2024, 5, 10),
    monthYearSelection: false,
    hovered: false,
    focused: true,
  )),
  ...goldenThemeVariants('month-year', (
    initialDate: DateTime(2024, 5, 10),
    monthYearSelection: true,
    hovered: false,
    focused: false,
  )),
  ...goldenThemeVariants('month-year-first', (
    initialDate: DateTime(2023),
    monthYearSelection: true,
    hovered: false,
    focused: false,
  )),
  ...goldenThemeVariants('month-year-last', (
    initialDate: DateTime(2026, 12, 15),
    monthYearSelection: true,
    hovered: false,
    focused: false,
  )),
});

class _MaterialLocalizations extends DefaultMaterialLocalizations {
  const _MaterialLocalizations(this.firstDayOfWeekIndex);

  @override
  final int firstDayOfWeekIndex;
}

class _MaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _MaterialLocalizationsDelegate(this.firstDayOfWeek);

  final int firstDayOfWeek;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) async =>
      _MaterialLocalizations(firstDayOfWeek);

  @override
  bool shouldReload(_MaterialLocalizationsDelegate old) =>
      firstDayOfWeek != old.firstDayOfWeek;
}

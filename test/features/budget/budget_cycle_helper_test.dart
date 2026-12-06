import 'package:fl_chart/fl_chart.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:meme_app/core/theme/app_theme.dart';
import 'package:meme_app/features/auth/controllers/auth_controller.dart';
import 'package:meme_app/features/budget/screens/budget_history_screen.dart';
import 'package:meme_app/features/profile/controllers/profile_controller.dart';
import 'package:meme_app/features/stats/controllers/stats_controller.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/utils/currency_formatter.dart';
import 'package:meme_app/data/models/budget_model.dart';
import 'package:meme_app/data/models/transaction_model.dart';
import 'package:meme_app/features/budget/services/budget_cycle_helper.dart';
import 'package:meme_app/features/budget/services/budget_cash_flow_series.dart';
import 'package:meme_app/features/budget/widgets/budget_cash_flow_chart.dart';

void main() {
  final created = DateTime(2026, 6, 15, 14, 30);
  final budget = BudgetModel.fromMap('food-budget', {
    'name': 'Food',
    'categoryKey': 'food',
    'budgetType': 'category',
    'period': 'monthly',
    'createdAt': created.toIso8601String(),
  });

  TransactionModel transaction(
    String id,
    DateTime date, {
    String category = 'food',
    String type = 'expense',
  }) =>
      TransactionModel.fromMap({
        'id': id,
        'category': category,
        'type': type,
        'amount': 10000,
        'createdAt': date,
      });

  final older = [
    transaction('last-month', DateTime(2026, 5, 30)),
    transaction('earlier-this-month', DateTime(2026, 6, 1)),
    transaction(
        'just-before', created.subtract(const Duration(microseconds: 1))),
  ];

  Widget historyApp(
    BudgetModel current, {
    List<TransactionModel> transactions = const [],
    String currency = 'USD',
    ThemeData? theme,
    Locale locale = const Locale('en'),
  }) =>
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthController>.value(value: _Auth()),
          ChangeNotifierProvider<StatsController>.value(
              value: _Stats(transactions)),
          ChangeNotifierProvider<ProfileController>.value(
              value: _Profile(currency)),
        ],
        child: MaterialApp(
          theme: theme ?? AppTheme.lightTheme,
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BudgetHistoryScreen(
            budget: current,
            budgetName: current.name,
            limitAmount: 10000,
            iconCodePoint: current.iconCodePoint,
            colorHex: current.colorHex,
          ),
        ),
      );

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await (FontLoader('ProximaSoft')
          ..addFont(rootBundle.load('assets/fonts/ProximaSoft-Bold.ttf')))
        .load();
  });

  testWidgets('Vietnamese comparison legend fits on one row on a narrow phone',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(historyApp(budget, locale: const Locale('vi')));
    await tester.pumpAndSettle();
    final legend = find
        .ancestor(of: find.text('Hạn mức'), matching: find.byType(FittedBox))
        .first;
    final labels = ['Hạn mức', 'Trong ngân sách', 'Vượt ngân sách']
        .map((label) => find.descendant(of: legend, matching: find.text(label)))
        .toList();
    final plot = tester.getRect(find.byType(BarChart));
    final centerY = tester.getCenter(labels.first).dy;
    var left = plot.left;
    for (final label in labels) {
      expect(tester.getCenter(label).dy, closeTo(centerY, 0.1));
      expect(tester.getTopLeft(label).dx, greaterThanOrEqualTo(left));
      left = tester.getTopRight(label).dx;
    }
    expect(left, lessThanOrEqualTo(plot.right + 0.1));
  });

  testWidgets(
      'Period detail distinguishes current and past periods in light and dark themes',
      (tester) async {
    final now = DateTime.now();
    final previous = DateTime(now.year, now.month - 1);
    final sample = budget.copyWith(createdAt: previous, colorHex: '#FF00AA');
    await tester.binding.setSurfaceSize(const Size(360, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await tester.pumpWidget(historyApp(sample, theme: theme));
      await tester.pumpAndSettle();
      final current = tester.widget<Material>(find
          .ancestor(of: find.text('Current'), matching: find.byType(Material))
          .first);
      final past = tester.widget<Material>(find
          .ancestor(
              of: find.text('Month ${previous.month}/${previous.year}'),
              matching: find.byType(Material))
          .first);
      expect(current.color!.b, greaterThan(current.color!.r));
      expect(current.color, isNot(past.color));
      expect(past.color, theme.colorScheme.surface);
      expect((current.shape! as RoundedRectangleBorder).side.color,
          isNot((past.shape! as RoundedRectangleBorder).side.color));
      expect(
          tester.widget<Text>(find.text('Current')).style!.color, Colors.white);
    }
  });

  testWidgets('Month columns show their year and details start at creation',
      (tester) async {
    final now = DateTime.now();
    final current = budget.copyWith(
        createdAt: DateTime(now.year, now.month, 1), colorHex: '#8461B6');

    await tester.binding.setSurfaceSize(const Size(360, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(historyApp(current));
    await tester.pumpAndSettle();
    for (final count in [6, 9, 3]) {
      await tester.tap(find.text('$count').first);
      await tester.pumpAndSettle();
      final first = DateTime(now.year, now.month - count + 1);
      String monthYear(DateTime d) =>
          '${d.month.toString().padLeft(2, '0')}/${d.year}';
      final heading = first.year == now.year
          ? '${now.year}'
          : '${monthYear(first)} \u2013 ${monthYear(now)}';
      final yearLabel = find.text(heading);
      expect(yearLabel, findsOneWidget);
      expect(
          tester.widget<Text>(yearLabel).style!.color, const Color(0xFF8461B6));
      final badge = find
          .ancestor(of: yearLabel, matching: find.byType(DecoratedBox))
          .first;
      final chart = find.byType(BarChart);
      expect(
          tester.getRect(badge).right, closeTo(tester.getRect(chart).right, 1));
      for (var i = 0; i < count; i++) {
        final month = DateTime(now.year, now.month - i);
        final label = 'M${month.month}';
        final monthFinder = find.text(label);
        expect(monthFinder, findsOneWidget);
        if (i > 0) {
          final next = DateTime(month.year, month.month + 1);
          final nextFinder = find.text('M${next.month}');
          expect(tester.getRect(monthFinder).right + 2,
              lessThan(tester.getRect(nextFinder).left));
        }
        final fullLabel = find.text('Month ${month.month}/${month.year}');
        expect(fullLabel, i == 0 ? findsNWidgets(2) : findsNothing);
      }
      final cashFlowChart = find.byType(BudgetCashFlowChart);
      expect(tester.widget<BudgetCashFlowChart>(cashFlowChart).periodLabel,
          'Month ${now.month}/${now.year}');
      final previous = DateTime(now.year, now.month - 1);
      final monthLabel = find.text('M${previous.month}');
      // Tap the empty bar column above its axis label.
      await tester.tapAt(
          Offset(tester.getCenter(monthLabel).dx, tester.getCenter(chart).dy));
      await tester.pumpAndSettle();
      expect(tester.widget<BudgetCashFlowChart>(cashFlowChart).periodLabel,
          'Month ${previous.month}/${previous.year}');
      expect(tester.widget<BudgetCashFlowChart>(cashFlowChart).series.points,
          isEmpty);
      await tester.tap(find.text('M${now.month}'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets(
      'Daily and weekly axes share a right-aligned year, including periods spanning New Year',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime.now();
    final nextDecember = DateTime(now.year + 1, 12, 29);
    for (final period in ['daily', 'weekly', 'biweekly']) {
      final cycleBudget =
          budget.copyWith(period: period, startDate: nextDecember);
      await tester.pumpWidget(historyApp(cycleBudget));
      await tester.pumpAndSettle();
      for (final count in [3, 6, 9]) {
        await tester.tap(find.text('$count').first);
        await tester.pumpAndSettle();
        final cycles = BudgetCycleHelper.getHistoricalCycles(cycleBudget, [],
            count: count, refDate: now);
        final first = cycles.first.startDate.year;
        final last = cycles.last.endDate.year;
        final heading = find.text(first == last ? '$last' : '$first – $last');
        final badge = find
            .ancestor(of: heading, matching: find.byType(DecoratedBox))
            .first;
        final chart = find.byType(BarChart);
        expect(tester.getRect(badge).right,
            closeTo(tester.getRect(chart).right, 1));
        expect(
            tester.getRect(badge).bottom, lessThan(tester.getRect(chart).top));
        final ticks = find.descendant(of: chart, matching: find.byType(Text));
        expect(ticks, findsNWidgets(count));
        double? previousRight;
        for (final (index, cycle) in cycles.indexed) {
          final compactDates = count >= 6;
          final sameMonth = index > 0 &&
              cycles[index - 1].startDate.month == cycle.startDate.month;
          final label = compactDates && sameMonth
              ? cycle.startDate.day.toString().padLeft(2, '0')
              : cycle.shortLabel;
          final tick = ticks.at(index);
          expect(tester.widget<Text>(tick).data, label);
          if (compactDates && previousRight != null) {
            expect(tester.getTopLeft(tick).dx - previousRight,
                greaterThanOrEqualTo(5.9));
          }
          previousRight = tester.getTopRight(tick).dx;
        }
        await tester.tap(ticks.at(1));
        await tester.pumpAndSettle();
        expect(
            tester
                .widget<BudgetCashFlowChart>(find.byType(BudgetCashFlowChart))
                .periodLabel,
            cycles[1].label);
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets(
      'Adjacent amounts fit within nine month columns on a narrow phone',
      (tester) async {
    final now = DateTime.now();
    final months = [
      for (var i = 0; i < 9; i++) DateTime(now.year, now.month - 8 + i)
    ];
    final amounts = [
      1720000,
      142000,
      136000,
      120000,
      131000,
      149000,
      135000,
      129000,
      132000
    ];
    final transactions = [
      for (var i = 0; i < months.length; i++)
        TransactionModel.fromMap({
          'id': 'expense-$i',
          'category': 'Food',
          'type': 'expense',
          'amount': amounts[i],
          'createdAt': months[i]
        }),
    ];
    await tester.binding.setSurfaceSize(const Size(320, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(historyApp(budget.copyWith(createdAt: months.first),
        transactions: transactions, currency: 'VND'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('9').first);
    await tester.pumpAndSettle();
    final plot = tester.getRect(find.byType(BarChart));
    for (var i = 0; i < months.length; i++) {
      final label = AppCurrencyFormatter.formatCompactFromVnd(
          amountVnd: amounts[i].toDouble(), currency: 'VND');
      final text = find.descendant(
          of: find
              .ancestor(of: find.byType(BarChart), matching: find.byType(Stack))
              .first,
          matching: find.text(label));
      // Transform the text's corners through FittedBox into screen coordinates.
      final left = tester.getTopLeft(text).dx;
      final right = tester.getTopRight(text).dx;
      final slot = plot.width / months.length;
      expect(left, greaterThanOrEqualTo(plot.left + i * slot + 1));
      expect(right, lessThanOrEqualTo(plot.left + (i + 1) * slot - 1));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Cash flow opens on latest bucket and tracks a horizontal drag inside a scrolling list',
      (tester) async {
    final series = BudgetCashFlowSeries.forPeriod(
        budget: budget,
        transactions: [
          transaction('expense', created),
          transaction('income', DateTime(2026, 6, 17), type: 'income')
        ],
        start: DateTime(2026, 6, 15),
        end: DateTime(2026, 6, 17, 23),
        now: DateTime(2026, 6, 18));
    await tester.binding.setSurfaceSize(const Size(320, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
          body: ListView(children: [
        BudgetCashFlowChart(
            series: series,
            periodLabel: 'June',
            color: Colors.blue,
            money: (v) => v.toStringAsFixed(0),
            compactMoney: (v) => (v / 1000).toStringAsFixed(1)),
        const SizedBox(height: 900)
      ])),
    ));
    await tester.pumpAndSettle();
    final chart = find.byType(LineChart);
    LineChartData data() => tester.widget<LineChart>(chart).data;
    final bounds = tester.getRect(chart);
    final gutter = data().titlesData.leftTitles.sideTitles.reservedSize;
    final expenseLegend = find.text('Expense');
    final incomeLegend = find.text('Income');
    expect(tester.getTopRight(expenseLegend).dx,
        lessThan(tester.getTopLeft(incomeLegend).dx));
    final zeroLabel = find.descendant(of: chart, matching: find.text('0.0'));
    expect(bounds.left + gutter - tester.getTopRight(zeroLabel).dx,
        greaterThanOrEqualTo(11.9));
    Offset at(double fraction) => Offset(
        bounds.left + gutter + (bounds.width - gutter) * fraction,
        bounds.center.dy);
    void expectValues(int index) {
      expect(data().showingTooltipIndicators, isEmpty);
      final box = find.byKey(const ValueKey('cashFlowCallout'));
      final rows = tester.widgetList<Text>(
          find.descendant(of: box, matching: find.byType(Text)));
      expect(rows.map((row) => row.data), [
        '\u25cf  ${index == 2 ? "10.0" : "0.0"}',
        '\u25cf  ${index == 0 ? "10.0" : "0.0"}',
      ]);
      final rect = tester.getRect(box);
      final x = at(data().extraLinesData.verticalLines.single.x / 2).dx;
      expect(x, inInclusiveRange(rect.left - 0.01, rect.right + 0.01));
      expect(rect.bottom, closeTo(bounds.top, 0.01));
      expect(rect.width, lessThan(bounds.width / 2));
    }

    double guideX() => data().extraLinesData.verticalLines.single.x;
    expect(data().extraLinesData.verticalLines.single.dashArray, isNotEmpty);
    expect(guideX(), 2);
    expectValues(2);
    final finger = await tester.startGesture(at(0.97));
    for (final fraction in [0.61, 0.15, 0.75, 0.93]) {
      await finger.moveTo(at(fraction));
      await tester.pump();
      expect(guideX(), closeTo(2 * fraction, 0.01));
      expectValues((2 * fraction).round());
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(guideX(), 2);
    await tester.tapAt(at(0.02));
    await tester.pumpAndSettle();
    expect(guideX(), 0);
    expectValues(0);
    await tester.dragFrom(at(0.5), const Offset(0, -90));
    await tester.pumpAndSettle();
    expect(tester.getRect(chart).top, lessThan(bounds.top));
  });

  test(
      'Cash flow groups income and expenses independently by day within the active budget period',
      () {
    final series = BudgetCashFlowSeries.forPeriod(
        budget: budget,
        transactions: [
          ...older,
          transaction('food-expense', created),
          transaction('food-income', DateTime(2026, 6, 16),
              type: 'income', category: 'Dining'),
          transaction('another-category', created, category: 'Shopping'),
          transaction('later-today', DateTime(2026, 6, 17, 16)),
        ],
        start: DateTime(2026, 6),
        end: DateTime(2026, 6, 30, 23, 59),
        now: DateTime(2026, 6, 17, 14));
    expect(series.points.map((p) => p.expense), [10000, 0, 0]);
    expect(series.points.map((p) => p.income), [0, 10000, 0]);
    expect(series.points.first.time, DateTime(2026, 6, 15));
    expect(series.points.last.time, DateTime(2026, 6, 17));
    expect(series.expense, 10000);
    expect(series.income, 10000);
  });

  test('Chart labels use the selected currency and preserve cents', () {
    String label(double amount, String currency) =>
        AppCurrencyFormatter.formatCompactFromVnd(
            amountVnd: amount, currency: currency);
    final rate = AppCurrencyFormatter.currentUsdToVndRate();
    expect(label(50 * rate, 'USD'), r'$50.00');
    expect(label(0.25 * rate, 'USD'), r'$0.25');
    expect(label(1500 * rate, 'USD'), r'$1.5K');
    expect(label(1300000, 'VND'), '1.3M \u20ab');
  });

  test(
      'December comparison includes the full window with zero spending before creation',
      () {
    final december = budget.copyWith(createdAt: DateTime(2026, 12, 5, 14));
    final periods = BudgetCycleHelper.getHistoricalCycles(
      december,
      [],
      refDate: DateTime(2026, 12, 20),
    );
    expect(periods.map((p) => p.startDate),
        [for (var month = 7; month <= 12; month++) DateTime(2026, month)]);
    expect(periods.map((p) => p.spentAmount), everyElement(0));
    final nextMonth = BudgetCycleHelper.getHistoricalCycles(
      december,
      [],
      refDate: DateTime(2027, 1, 1),
    );
    expect(nextMonth.skip(4).map((p) => p.startDate),
        [DateTime(2026, 12), DateTime(2027, 1)]);
  });

  test('A new monthly budget starts empty even with earlier food expenses', () {
    expect(BudgetCycleHelper.calculateCycleSpent(budget, older, created), 0);
  });

  test(
      'Totals, history and details share the creation cutoff and cycle boundaries',
      () {
    final july = DateTime(2026, 7);
    final transactions = [
      ...older,
      transaction('at-creation', created),
      transaction('later', DateTime(2026, 6, 16), category: 'Dining'),
      transaction('other-category', created, category: 'Shopping'),
      transaction('income', created, type: 'income'),
      transaction('next-month', july),
    ];
    final history = BudgetCycleHelper.getHistoricalCycles(
      budget,
      transactions,
      count: 3,
      refDate: july,
    );
    expect(history.map((cycle) => cycle.startDate),
        [DateTime(2026, 5), DateTime(2026, 6), july]);
    expect(history.map((cycle) => cycle.spentAmount), [0, 20000, 10000]);
    expect(BudgetCycleHelper.calculateCycleSpent(budget, transactions, july),
        10000);

    final june = history[1];
    final details = BudgetCycleHelper.expensesInPeriod(
      budget,
      transactions,
      startDate: june.startDate,
      endDate: june.endDate,
    );
    expect(details.map((tx) => tx.id), ['at-creation', 'later']);
  });
}

class _Auth extends Fake with ChangeNotifier implements AuthController {
  @override
  User? get user => null;
}

class _Stats extends Fake with ChangeNotifier implements StatsController {
  @override
  bool get isLoading => false;
  @override
  final List<TransactionModel> transactions;
  _Stats(this.transactions);
}

class _Profile extends Fake with ChangeNotifier implements ProfileController {
  @override
  final String currency;
  _Profile(this.currency);
}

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

  testWidgets('Month columns show their year and details start at creation',
      (tester) async {
    final now = DateTime.now();
    final current = budget.copyWith(
        createdAt: DateTime(now.year, now.month, 1), colorHex: '#8461B6');
    await (FontLoader('ProximaSoft')
          ..addFont(rootBundle.load('assets/fonts/ProximaSoft-Bold.ttf')))
        .load();
    await tester.binding.setSurfaceSize(const Size(360, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthController>.value(value: _Auth()),
        ChangeNotifierProvider<StatsController>.value(value: _Stats()),
        ChangeNotifierProvider<ProfileController>.value(value: _Profile()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        locale: const Locale('en'),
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
    ));
    await tester.pumpAndSettle();
    for (final count in [6, 12, 3]) {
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
        expect(find.text('Month ${month.month}/${month.year}'),
            i == 0 ? findsOneWidget : findsNothing);
      }
    }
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
  List<TransactionModel> get transactions => [];
}

class _Profile extends Fake with ChangeNotifier implements ProfileController {
  @override
  String get currency => 'USD';
}

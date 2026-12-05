import '../../../data/models/budget_model.dart';
import '../../../data/models/transaction_model.dart';
import 'budget_cycle_helper.dart';

enum BudgetTimeUnit { hour, day, month }

typedef BudgetCashFlowPoint = ({
  DateTime time,
  double income,
  double expense,
});

class BudgetCashFlowSeries {
  final BudgetTimeUnit unit;
  final List<BudgetCashFlowPoint> points;
  final double income;
  final double expense;

  const BudgetCashFlowSeries._(
      this.unit, this.points, this.income, this.expense);

  factory BudgetCashFlowSeries.forPeriod({
    required BudgetModel budget,
    required List<TransactionModel> transactions,
    required DateTime start,
    required DateTime end,
    required DateTime now,
  }) {
    final first = start.isBefore(budget.createdAt) ? budget.createdAt : start;
    final last = end.isAfter(now) ? now : end;
    final unit = start.year == end.year &&
            start.month == end.month &&
            start.day == end.day
        ? BudgetTimeUnit.hour
        : end.difference(start).inDays > 62
            ? BudgetTimeUnit.month
            : BudgetTimeUnit.day;
    if (last.isBefore(first)) return BudgetCashFlowSeries._(unit, [], 0, 0);

    DateTime bucketStart(DateTime t) => switch (unit) {
          BudgetTimeUnit.hour => DateTime(t.year, t.month, t.day, t.hour),
          BudgetTimeUnit.day => DateTime(t.year, t.month, t.day),
          BudgetTimeUnit.month => DateTime(t.year, t.month),
        };
    DateTime nextBucket(DateTime t) => switch (unit) {
          BudgetTimeUnit.hour => t.add(const Duration(hours: 1)),
          BudgetTimeUnit.day => DateTime(t.year, t.month, t.day + 1),
          BudgetTimeUnit.month => DateTime(t.year, t.month + 1),
        };
    final amounts = <DateTime, ({double income, double expense})>{};
    for (final tx in transactions) {
      if (tx.createdAt.isBefore(first) ||
          tx.createdAt.isAfter(last) ||
          !BudgetCycleHelper.matchesCategory(budget, tx.category) ||
          !(tx.type == 'expense' || tx.isPersonalIncome)) {
        continue;
      }
      final key = bucketStart(tx.createdAt);
      final previous = amounts[key] ?? (income: 0.0, expense: 0.0);
      amounts[key] = (
        income: previous.income + (tx.isPersonalIncome ? tx.amount : 0),
        expense: previous.expense + (tx.type == 'expense' ? tx.amount : 0)
      );
    }

    final points = <BudgetCashFlowPoint>[];
    var income = 0.0;
    var expense = 0.0;
    for (var bucket = bucketStart(first);
        !bucket.isAfter(last);
        bucket = nextBucket(bucket)) {
      final amountsHere = amounts[bucket];
      income += amountsHere?.income ?? 0;
      expense += amountsHere?.expense ?? 0;
      points.add((
        time: bucket,
        income: amountsHere?.income ?? 0,
        expense: amountsHere?.expense ?? 0,
      ));
    }
    return BudgetCashFlowSeries._(unit, points, income, expense);
  }
}

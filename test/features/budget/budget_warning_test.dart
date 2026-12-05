import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/utils/currency_formatter.dart';
import 'package:meme_app/data/models/budget_model.dart';
import 'package:meme_app/data/repositories/budget_repository.dart';
import 'package:meme_app/features/budget/controllers/budget_controller.dart';

class _Repository extends Fake implements BudgetRepository {}

void main() {
  final controller = BudgetController(budgetRepository: _Repository());
  final rate = AppCurrencyFormatter.currentUsdToVndRate();
  BudgetModel budget(String name, String type, double limit, double spent) =>
      BudgetModel.fromMap(name, {
        'name': name,
        'budgetType': type,
        'limitAmount': limit * rate,
        'spentAmount': spent * rate,
      });
  final total = budget('Tổng chi tiêu', 'total', 38.35, 2561.03);
  final food = budget('Ăn uống', 'category', 50298.03, 119.67);

  test('Food uses its own remaining balance in either budget order', () {
    for (final order in [
      [total, food],
      [food, total]
    ]) {
      controller.budgets = order;
      final selected =
          controller.findApplicableBudgetForExpense(category: 'Food')!;
      expect(selected, same(food));
      expect(
          selected.spentAmount + 80.36 * rate, lessThan(selected.limitAmount));
      expect(selected.spentAmount + 80359 * rate,
          greaterThan(selected.limitAmount));
    }
  });

  test('Overall budget is the fallback only for unmatched categories', () {
    controller.budgets = [total, food];
    expect(controller.findApplicableBudgetForExpense(category: 'Shopping'),
        same(total));
    controller.budgets = [food];
    expect(controller.findApplicableBudgetForExpense(category: 'Shopping'),
        isNull);
  });
}

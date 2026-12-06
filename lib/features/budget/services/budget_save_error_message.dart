import '../../../data/repositories/budget_repository.dart';
import '../../../l10n/generated/app_localizations.dart';

extension BudgetSaveMessages on AppLocalizations {
  String budgetSaveErrorMessage(Object error, {required String fallback}) {
    if (error is! BudgetSaveError) return fallback;
    return switch (error) {
      BudgetSaveError.emptyName => pleaseEnterBudgetName,
      BudgetSaveError.invalidAmount => budgetAmountPositive,
      BudgetSaveError.duplicateName => budgetNameAlreadyExists,
      BudgetSaveError.notFound => budgetNotFound,
    };
  }
}

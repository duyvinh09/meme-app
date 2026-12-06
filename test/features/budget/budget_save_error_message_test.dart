import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/data/repositories/budget_repository.dart';
import 'package:meme_app/features/budget/services/budget_save_error_message.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';

void main() {
  for (final (language, expected) in [
    ('en', 'A budget with this name already exists.'),
    ('vi', 'Đã có ngân sách mang tên này.'),
  ]) {
    test('Budget save errors follow the $language locale', () async {
      final l10n = await AppLocalizations.delegate.load(Locale(language));
      for (final fallback in [
        l10n.cannotCreateBudget,
        l10n.cannotUpdateBudget
      ]) {
        expect(
          l10n.budgetSaveErrorMessage(BudgetSaveError.duplicateName,
              fallback: fallback),
          expected,
        );
        expect(
          l10n.budgetSaveErrorMessage(Exception('backend message'),
              fallback: fallback),
          fallback,
        );
      }
    });
  }
}

import 'package:flutter/material.dart';

import '../../../core/extensions/localization_extension.dart';

class BudgetLimitDialog extends StatelessWidget {
  const BudgetLimitDialog({
    super.key,
    required this.budgetName,
    required this.limit,
    required this.over,
  });

  final String budgetName;
  final String limit;
  final String over;

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final labelStyle =
        theme.textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant);
    final valueStyle =
        theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);

    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: FittedBox(
        alignment: AlignmentDirectional.centerStart,
        fit: BoxFit.scaleDown,
        child: Text(
          strings.overBudgetLimitTitle,
          maxLines: 1,
          softWrap: false,
          style:
              theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(strings.budgetNameLabel, style: labelStyle),
          Text(budgetName, style: valueStyle),
          const SizedBox(height: 12),
          Text(strings.budgetLimitLegend, style: labelStyle),
          Text(limit, style: valueStyle),
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strings.budgetExcessAmount,
                      style: theme.textTheme.labelMedium
                          ?.copyWith(color: colors.onErrorContainer)),
                  Text(over,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colors.onErrorContainer,
                      )),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(strings.confirmSaveOverBudget),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel)),
        FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.saveAnyway)),
      ],
    );
  }
}

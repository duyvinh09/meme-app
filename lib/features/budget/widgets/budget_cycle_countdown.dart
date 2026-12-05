import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/localization_extension.dart';
import '../../../data/models/budget_model.dart';
import '../services/budget_cycle_helper.dart';

class BudgetCycleCountdown extends StatelessWidget {
  const BudgetCycleCountdown(
      {super.key, required this.budget, required this.now});

  final BudgetModel budget;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final cycle = BudgetCycleHelper.getCurrentCycle(budget, now);
    final end = cycle.endDate;
    final today = DateTime.utc(now.year, now.month, now.day);
    final lastDay = DateTime.utc(end.year, end.month, end.day);
    final days = lastDay.difference(today).inDays;
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context);
    String dateLabel(DateTime date) {
      final includeYear = date.year != now.year;
      if (locale.languageCode == 'vi') {
        return DateFormat(includeYear ? 'dd/MM/yyyy' : 'dd/MM', 'vi')
            .format(date);
      }
      return (includeYear
              ? DateFormat.yMMMd(locale.toString())
              : DateFormat.MMMd(locale.toString()))
          .format(date);
    }

    String remaining;
    String? endLabel;
    if (days < 0) {
      remaining = l10n.cycleEndedOn(dateLabel(end));
    } else if (now.isBefore(cycle.startDate)) {
      remaining = l10n.cycleStartsOn(dateLabel(cycle.startDate));
      endLabel = l10n.cycleEndsOn(dateLabel(end));
    } else if (days == 0) {
      remaining = l10n.cycleEndsToday;
    } else if (days == 1) {
      remaining = l10n.cycleEndsTomorrow;
    } else {
      if (budget.period == 'yearly' && now.month < end.month) {
        // The annual cycle ends on 31 December, so every starting day exists in the end month.
        final months = end.month - now.month;
        final extraDays = end.day - now.day;
        remaining = extraDays == 0
            ? l10n.cycleMonthsLeft(months)
            : l10n.cycleMonthsDaysLeft(months, extraDays);
      } else {
        remaining = l10n.cycleDaysLeft(days);
      }
      endLabel = l10n.cycleEndsOn(dateLabel(end));
    }

    return Text.rich(
        TextSpan(children: [
          TextSpan(
              text: remaining,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          if (endLabel != null)
            TextSpan(
                text: ' · $endLabel', style: AppTextStyles.caption(context)),
        ]),
        style: AppTextStyles.caption(context)
            .copyWith(color: Theme.of(context).colorScheme.onSurface));
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/data/models/budget_model.dart';
import 'package:meme_app/features/budget/widgets/budget_cycle_countdown.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';

void main() {
  testWidgets('Counts calendar days and months to the end of the current cycle',
      (tester) async {
    final base = BudgetModel.fromMap('food', {'createdAt': '2026-12-01'});
    Future<void> check(String period, DateTime now, String label,
        {DateTime? start, DateTime? end, String language = 'vi'}) async {
      await tester.pumpWidget(MaterialApp(
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
            body: BudgetCycleCountdown(
                budget: base.copyWith(
                    period: period, startDate: start, endDate: end),
                now: now)),
      ));
      await tester.pumpAndSettle();
      expect(find.text(label), findsOneWidget);
    }

    final dec5 = DateTime(2026, 12, 5, 23, 59);
    await check('daily', dec5, 'Kết thúc hôm nay');
    await check('weekly', dec5, 'Kết thúc ngày mai');
    await check('biweekly', dec5, 'Còn 9 ngày · Kết thúc 14/12');
    await check('monthly', dec5, 'Còn 26 ngày · Kết thúc 31/12');
    await check('yearly', dec5, 'Còn 26 ngày · Kết thúc 31/12');
    await check('yearly', DateTime(2026, 11, 30),
        'Còn 1 tháng 1 ngày · Kết thúc 31/12');
    await check(
        'yearly', DateTime(2026, 10, 31), 'Còn 2 tháng · Kết thúc 31/12');
    await check(
        'yearly', DateTime(2026, 11, 30), '1 month 1 day left · Ends Dec 31',
        language: 'en');
    await check('yearly', DateTime(2026, 12, 31), 'Kết thúc hôm nay');
    await check(
        'monthly', DateTime(2028, 2, 27), 'Còn 2 ngày · Kết thúc 29/02');
    await check('custom', dec5, 'Đã kết thúc 03/12',
        start: DateTime(2026, 12, 1), end: DateTime(2026, 12, 3));
    await check('custom', dec5, 'Bắt đầu 09/12 · Kết thúc 02/01/2027',
        start: DateTime(2026, 12, 9), end: DateTime(2027, 1, 2));
  });
}

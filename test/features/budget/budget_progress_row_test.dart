import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/theme/app_theme.dart';
import 'package:meme_app/features/budget/widgets/budget_progress_row.dart';

void main() {
  testWidgets('Dark budget track stays visible at zero percent',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: const Scaffold(
        body: Card(child: BudgetProgressRow(ratio: 0, color: Colors.green)),
      ),
    ));

    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(AppTheme.darkTheme.scaffoldBackgroundColor, const Color(0xFF090A0F));
    expect(AppTheme.darkTheme.colorScheme.surface, const Color(0xFF141722));
    expect(bar.backgroundColor, const Color(0xFF222636));
    expect(find.text('0%'), findsOneWidget);
  });

  testWidgets('Photo scope keeps the previous dark palette', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: Builder(
        builder: (context) => AppTheme.photoTheme(
          context,
          Builder(
            builder: (context) {
              final theme = Theme.of(context);
              expect(theme.scaffoldBackgroundColor, const Color(0xFF090A0F));
              expect(theme.colorScheme.surface, const Color(0xFF141722));
              return const SizedBox();
            },
          ),
        ),
      ),
    ));
  });

  for (final (ratio, label, fill) in [
    (0.0, '0%', 0.0),
    (0.08, '8%', 0.08),
    (1.0, '100%', 1.0),
    (1.25, '125%', 1.0),
  ]) {
    testWidgets('Shows $label beside the progress bar', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Center(
          child: SizedBox(
            width: 180,
            child: BudgetProgressRow(ratio: ratio, color: Colors.green),
          ),
        ),
      ));
      final bar = find.byType(LinearProgressIndicator);
      final text = find.text(label);
      expect(text, findsOneWidget);
      expect(tester.widget<LinearProgressIndicator>(bar).value, fill);
      expect(tester.getRect(text).left - tester.getRect(bar).right, 8);
      expect(
          tester.getCenter(bar).dy, closeTo(tester.getCenter(text).dy, 0.01));
      expect(tester.takeException(), isNull);
    });
  }
}

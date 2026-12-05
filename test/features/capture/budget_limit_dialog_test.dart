import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/theme/app_theme.dart';
import 'package:meme_app/features/capture/widgets/budget_limit_dialog.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';

void main() {
  testWidgets(
      'Vietnamese budget warning fits the complete title and preserves both actions',
      (tester) async {
    await (FontLoader('ProximaSoft')
          ..addFont(rootBundle.load('assets/fonts/ProximaSoft-Bold.ttf')))
        .load();
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    bool? result;
    for (final save in [false, true]) {
      await tester.pumpWidget(MaterialApp(
        theme: save ? AppTheme.darkTheme : AppTheme.lightTheme,
        locale: const Locale('vi'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(save ? 1.4 : 1)),
          child: child!,
        ),
        home: Builder(
            builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () async {
                        result = await showDialog<bool>(
                            context: context,
                            builder: (_) => const BudgetLimitDialog(
                                  budgetName: 'Ăn uống',
                                  limit: r'$50,298.03',
                                  over: r'$509,890.87',
                                ));
                      },
                      child: const Text('Open')),
                )),
      ));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final title = find.text('Vượt mục tiêu ngân sách');
      final paragraph = tester.renderObject<RenderParagraph>(title);
      expect(paragraph.maxLines, 1);
      expect(paragraph.didExceedMaxLines, isFalse);
      final titleBox = tester.getRect(title);
      final dialogBox = tester.getRect(find.byType(AlertDialog));
      expect(titleBox.left, greaterThanOrEqualTo(dialogBox.left));
      expect(titleBox.right, lessThanOrEqualTo(dialogBox.right));
      expect(find.text('Ăn uống'), findsOneWidget);
      expect(find.text(r'$50,298.03'), findsOneWidget);
      expect(find.text('Số tiền vượt'), findsOneWidget);
      expect(find.text(r'$509,890.87'), findsOneWidget);
      await tester.tap(save
          ? find.byType(FilledButton)
          : find.descendant(
              of: find.byType(AlertDialog), matching: find.byType(TextButton)));
      await tester.pumpAndSettle();
      expect(result, save);
    }
  });
}

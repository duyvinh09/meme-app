import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/utils/currency_formatter.dart';
import 'package:meme_app/features/chat/screens/group_chat_conversation_screen.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';

void main() {
  for (final language in ['vi', 'en']) {
    testWidgets(
        'Group expense and fund messages use viewer currency in $language',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        locale: Locale(language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const Scaffold(),
      ));
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(Scaffold));
      String render(String message,
              {String currency = 'USD', double? amount}) =>
          GroupChatConversationScreen.localizeGroupSystemText(context, message,
              currency: currency, amountVnd: amount);
      final usd =
          AppCurrencyFormatter.formatFromVnd(amountVnd: 50000, currency: 'USD');
      for (final text in [
        'Nam Lê đã thêm chi tiêu 50.000\u00a0₫ cho "Ăn uống"',
        'Nam Lê đã nạp 50.000 ₫ vào quỹ nhóm',
        'Nam Lê đã đóng góp 50.000 đ cho Mai trong nhóm',
        'Nam Lê deposited 50,000 VND to group fund',
      ]) {
        expect(render(text), contains(usd));
        expect(render(text, currency: 'VND'), isNot(contains(usd)));
      }
      const log = 'Nam Lê đã đóng góp 50.000 ₫ vào quỹ nhóm';
      expect(
          render(log, amount: 120000),
          contains(AppCurrencyFormatter.formatFromVnd(
              amountVnd: 120000, currency: 'USD')));
      expect(render('Chi phí dự kiến 50.000 ₫'), 'Chi phí dự kiến 50.000 ₫');
    });
  }
}

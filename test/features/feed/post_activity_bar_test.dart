import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/theme/app_theme.dart';
import 'package:meme_app/data/models/post_reaction_model.dart';
import 'package:meme_app/data/models/post_view_model.dart';
import 'package:meme_app/data/models/transaction_model.dart';
import 'package:meme_app/features/chat/controllers/chat_controller.dart';
import 'package:meme_app/features/feed/widgets/post_activity_bar.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets(
      'Empty activity label stays on one line and truncates only when needed',
      (tester) async {
    await (FontLoader('ProximaSoft')
          ..addFont(rootBundle.load('assets/fonts/ProximaSoft-Bold.ttf')))
        .load();
    final chat = _Chat();
    addTearDown(chat.dispose);
    final post = TransactionModel.fromMap({'id': 'post'});
    for (final width in [170.0, 320.0]) {
      await tester.pumpWidget(ChangeNotifierProvider<ChatController>.value(
        value: chat,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('vi'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
              body: Center(
                  child: SizedBox(
                      width: width,
                      child: PostActivityBar(transaction: post)))),
        ),
      ));
      await tester.pumpAndSettle();
      final label =
          AppLocalizations.of(tester.element(find.byType(PostActivityBar)))!
              .noPostActivityYet;
      final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
      expect(paragraph.maxLines, 1);
      expect(paragraph.overflow, TextOverflow.ellipsis);
      expect(paragraph.didExceedMaxLines, width == 170);
    }
  });
}

class _Chat extends Fake with ChangeNotifier implements ChatController {
  @override
  Stream<List<PostViewModel>> postViewsStream(String postId) =>
      const Stream.empty();
  @override
  Stream<List<PostReactionModel>> postReactionsStream(String postId) =>
      const Stream.empty();
}

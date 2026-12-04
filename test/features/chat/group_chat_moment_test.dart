import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/data/models/chat_message_model.dart';
import 'package:meme_app/data/models/transaction_model.dart';
import 'package:meme_app/data/repositories/transaction_repository.dart';
import 'package:meme_app/features/auth/controllers/auth_controller.dart';
import 'package:meme_app/features/chat/screens/group_chat_conversation_screen.dart';
import 'package:meme_app/features/home/screens/moment_viewer_screen.dart';
import 'package:meme_app/features/profile/controllers/profile_controller.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('Shared card opens its original post and returns to the chat',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = _Repository();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthController>(create: (_) => _Auth()),
        ChangeNotifierProvider<ProfileController>(create: (_) => _Profile()),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Builder(builder: (context) {
          return Column(children: [
            for (final id in ['post-a', 'post-b', 'deleted', 'denied', ''])
              TextButton(
                onPressed: () => openGroupChatMoment(
                  context,
                  ChatMessageModel(
                    id: 'message',
                    senderId: 'sender',
                    receiverId: 'group',
                    text: '',
                    type: 'post_reply',
                    postId: id,
                    postOwnerId: 'author',
                    createdAt: DateTime(2026),
                  ),
                  groupId: 'group',
                  repository: repo,
                ),
                child: Text('Card [$id]'),
              ),
          ]);
        })),
      ),
    ));
    for (final id in ['post-b', 'post-a']) {
      await tester.tap(find.text('Card [$id]'));
      await tester.pumpAndSettle();
      final viewer =
          tester.widget<MomentViewerScreen>(find.byType(MomentViewerScreen));
      expect(viewer.transactions.single.id, id);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Card [$id]').hitTestable(), findsOneWidget);
    }
    for (final (id, warning) in [
      ('deleted', 'This moment was deleted or you cannot view it.'),
      ('denied', 'You cannot view this moment.'),
      ('', 'The message has no valid moment ID.'),
    ]) {
      await tester.tap(find.text('Card [$id]'));
      await tester.pumpAndSettle();
      expect(find.text(warning), findsOneWidget);
      expect(find.byType(MomentViewerScreen), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    }
    expect(repo.requests, ['post-b', 'post-a', 'deleted', 'denied']);
  });
}

class _Repository extends Fake implements TransactionRepository {
  final requests = <String>[];
  @override
  Future<TransactionModel?> fetchSharedMoment({
    required String postId,
    required String viewerId,
    required String groupId,
    String? ownerId,
  }) async {
    expect((viewerId, groupId, ownerId), ('viewer', 'group', 'author'));
    requests.add(postId);
    if (postId == 'deleted') return null;
    if (postId == 'denied') {
      throw FirebaseException(
          plugin: 'cloud_firestore', code: 'permission-denied');
    }
    return TransactionModel.fromMap({'id': postId, 'userId': ownerId});
  }
}

class _Auth extends ChangeNotifier implements AuthController {
  @override
  final user = _User();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _User extends Fake implements User {
  @override
  String get uid => 'viewer';
}

class _Profile extends ChangeNotifier implements ProfileController {
  @override
  String get currency => 'VND';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

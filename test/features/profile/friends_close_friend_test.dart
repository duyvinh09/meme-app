import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/services/local_settings_service.dart';
import 'package:meme_app/data/repositories/user_repository.dart';
import 'package:meme_app/features/auth/controllers/auth_controller.dart';
import 'package:meme_app/features/profile/screens/friends_screen.dart';
import 'package:meme_app/features/profile/widgets/avatar_with_frame.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';
import 'package:provider/provider.dart';

void main() {
  final closeFriendBadge = find.byWidgetPredicate(
    (widget) =>
        widget is Semantics && widget.properties.label == 'Close Friend',
  );
  Future<void> mount(WidgetTester tester, _FriendsRepository repository) async {
    await tester.binding.setSurfaceSize(const Size(320, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthController>(create: (_) => _Auth()),
          ChangeNotifierProvider<LocalSettingsService>(
            create: (_) => _LocalSettings(),
          ),
          Provider<UserRepository>.value(value: repository),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: FriendsScreen(),
        ),
      ),
    );
    repository.emit();
    await tester.pumpAndSettle();
  }

  testWidgets('Avatar badge and filter update before the write finishes',
      (tester) async {
    final repository = _FriendsRepository();
    addTearDown(repository.friends.close);
    await mount(tester, repository);
    final avatar = find.byType(AvatarWithFrame);
    final before = tester.getRect(avatar);
    final username = find.text('@very_long_friend_username');
    final usernameBefore = tester.getRect(username);
    final star = find.widgetWithIcon(IconButton, Icons.star_outline_rounded);
    await tester.tap(star);
    await tester.pumpAndSettle();
    expect(repository.pending.isCompleted, isFalse);
    expect(find.widgetWithIcon(IconButton, Icons.star_rounded), findsOneWidget);
    expect(find.text('Close Friend'), findsNothing);
    expect(closeFriendBadge, findsOneWidget);
    final starCenter = tester.getCenter(closeFriendBadge);
    expect(starCenter.dx, greaterThan(before.center.dx));
    expect(starCenter.dy, greaterThan(before.center.dy));
    expect(tester.getRect(avatar), before);
    expect(tester.getRect(username), usernameBefore);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Close Friends'));
    await tester.pumpAndSettle();
    expect(find.text('Close Friends (1)'), findsOneWidget);
    expect(find.text('@very_long_friend_username'), findsOneWidget);

    repository.saved = true;
    repository.pending.complete();
    repository.emit();
    await tester.pumpAndSettle();
    expect(find.widgetWithIcon(IconButton, Icons.star_rounded), findsOneWidget);
    expect(repository.subscriptions, 1);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await mount(tester, repository);
    expect(find.widgetWithIcon(IconButton, Icons.star_rounded), findsOneWidget);
    expect(closeFriendBadge, findsOneWidget);
  });

  testWidgets('Failed removal restores the friend, count and star',
      (tester) async {
    final repository = _FriendsRepository()..saved = true;
    addTearDown(repository.friends.close);
    await mount(tester, repository);
    await tester.tap(find.text('Close Friends'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithIcon(IconButton, Icons.star_rounded));
    await tester.pumpAndSettle();
    expect(find.text('No close friends yet'), findsOneWidget);
    expect(find.text('Close Friends (0)'), findsOneWidget);
    expect(closeFriendBadge, findsNothing);

    repository.pending.completeError(StateError('Write failed'));
    await tester.pumpAndSettle();
    expect(find.text('Close Friends (1)'), findsOneWidget);
    expect(closeFriendBadge, findsOneWidget);
    expect(find.widgetWithIcon(IconButton, Icons.star_rounded), findsOneWidget);
    expect(
      find.text('Could not update Close Friend status. Please try again.'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });
}

class _FriendsRepository extends Fake implements UserRepository {
  final friends = StreamController<List<Map<String, dynamic>>>.broadcast();
  final pending = Completer<void>();
  bool saved = false;
  int subscriptions = 0;

  void emit() => friends.add([
        {
          'uid': 'friend',
          'name': 'Friend',
          'username': 'very_long_friend_username',
          'isCloseFriend': saved,
        },
      ]);

  @override
  Stream<List<Map<String, dynamic>>> streamFriends(String uid) {
    subscriptions++;
    return friends.stream;
  }

  @override
  Stream<List<Map<String, dynamic>>> streamFriendRequests(String uid) =>
      Stream.value([]);

  @override
  Stream<List<Map<String, dynamic>>> streamSentFriendRequests(String uid) =>
      Stream.value([]);

  @override
  Future<void> toggleCloseFriend({
    required String myUid,
    required String friendUid,
    required bool isCloseFriend,
  }) =>
      pending.future;
}

class _Auth extends ChangeNotifier implements AuthController {
  @override
  final User user = _User();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _User extends Fake implements User {
  @override
  String get uid => 'viewer';
}

class _LocalSettings extends LocalSettingsService {
  @override
  bool get showActiveStatus => true;
}

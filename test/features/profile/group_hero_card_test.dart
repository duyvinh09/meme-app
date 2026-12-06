import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/features/profile/screens/group_detail_screen.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';

void main() {
  Widget card(
      {required bool owner, String language = 'en', VoidCallback? onChat}) {
    return MaterialApp(
      locale: Locale(language),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
          body: GroupHeroCard(
        isOwner: owner,
        groupName: 'Private Group',
        memberCount: 3,
        groupColor: Colors.green,
        onOpenChat: onChat,
      )),
    );
  }

  testWidgets('Owner can hover the crown and still open chat', (tester) async {
    var opened = false;
    await tester.pumpWidget(card(owner: true, onChat: () => opened = true));
    await tester.pumpAndSettle();
    expect(find.text('Owner'), findsOneWidget);
    expect(find.text('Group Owner'), findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    await mouse.moveTo(tester.getCenter(find.byTooltip('Group Owner')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Group Owner'), findsOneWidget);
    await mouse.removePointer();
    await tester.tap(find.text('Group Chat'));
    expect(opened, isTrue);
  });

  testWidgets('Owner can tap the localized crown and members see no badge',
      (tester) async {
    await tester.pumpWidget(card(owner: true, language: 'vi'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Chủ nhóm'));
    await tester.pumpAndSettle();
    expect(find.text('Chủ nhóm'), findsNWidgets(2));
    await tester.pumpWidget(card(owner: false, language: 'vi'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Chủ nhóm'), findsNothing);
    expect(find.text('Chủ nhóm'), findsNothing);
  });
}

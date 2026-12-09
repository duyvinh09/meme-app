import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/widgets/group_expense_badge.dart';
import 'package:meme_app/data/models/transaction_model.dart';
import 'package:meme_app/features/home/widgets/shake_photo_memory_tray.dart';
import 'package:meme_app/features/profile/controllers/profile_controller.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('daily timeline labels group expenses and badges their photos',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'shake_tray_show_floating_photos': false,
    });
    final photo = File('assets/icons/memeapp_favicon.png').absolute.path;
    final transactions = [
      _expense('personal', minute: 0, groupName: 'Cá nhân', imageUrl: photo),
      _expense('contribution',
          minute: 1,
          groupName: 'Nạp quỹ',
          privacy: 'group',
          imageUrl: photo,
          category: 'Quỹ nhóm'),
      _expense('group',
          minute: 2, groupName: 'Bạn bè', privacy: 'group', imageUrl: photo),
      _expense('legacy', minute: 3, privacy: 'group'),
    ];
    await tester.pumpWidget(
      ChangeNotifierProvider<ProfileController>(
        create: (_) => _Profile(),
        child: MaterialApp(
          locale: const Locale('vi'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ShakePhotoMemoryTray(
              transactions: transactions,
              isActive: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final badges = find.byWidgetPredicate(
      (widget) => widget is GroupExpenseBadge && !widget.compact,
    );
    expect(badges, findsNWidgets(2));
    expect(find.descendant(of: badges, matching: find.text('Bạn bè')),
        findsOneWidget);
    expect(find.descendant(of: badges, matching: find.text('Nhóm')),
        findsOneWidget);

    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pumpAndSettle();
    final photoBadges = find.byWidgetPredicate(
      (widget) => widget is GroupExpenseBadge && widget.compact,
    );
    expect(photoBadges, findsOneWidget);
    final badge = tester.widget<GroupExpenseBadge>(photoBadges);
    expect(badge.groupName, 'Bạn bè');
    expect(tester.getSize(photoBadges), const Size.square(16));
    expect(find.descendant(of: photoBadges, matching: find.byType(Text)),
        findsNothing);
  });
}

TransactionModel _expense(
  String id, {
  required int minute,
  String? groupName,
  String privacy = 'private',
  String category = 'Ăn uống',
  String imageUrl = '',
}) =>
    TransactionModel.fromMap({
      'id': id,
      'createdAt': DateTime(2026, 12, 9, 12, minute),
      'amount': 28000,
      'caption': id,
      'type': 'expense',
      'privacy': privacy,
      'category': category,
      'groupName': groupName,
      'imageUrl': imageUrl,
    });

class _Profile extends ChangeNotifier implements ProfileController {
  @override
  String get currency => 'VND';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

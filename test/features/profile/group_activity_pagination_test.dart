import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/data/models/transaction_model.dart';
import 'package:meme_app/data/repositories/transaction_repository.dart';
import 'package:meme_app/features/profile/screens/group_detail_screen.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';
import 'package:provider/provider.dart';

class _Transactions extends Fake implements TransactionRepository {
  final updates = StreamController<List<TransactionModel>>.broadcast();
  @override
  Stream<List<TransactionModel>> streamGroupTransactions(String groupId) =>
      updates.stream;
}

void main() {
  testWidgets(
      'pages group transactions by date and adjusts to filters and removals',
      (tester) async {
    final repo = _Transactions();
    addTearDown(repo.updates.close);
    final rows = List.generate(
        16,
        (i) => TransactionModel.fromMap({
              'id': 'tx-$i',
              'createdAt': DateTime(2026, 1, i + 1),
              'type': i.isEven ? 'income' : 'expense',
              'privacy': 'group',
              'caption': 'Entry $i',
              'amount': 100,
              'category': 'Food',
            }));
    await tester.pumpWidget(Provider<TransactionRepository>.value(
        value: repo,
        child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(
                body: SingleChildScrollView(
                    child: GroupTransactionActivitySection(
              groupId: 'group',
              groupColor: Colors.blue,
              currency: 'VND',
              members: const [],
              money: (n) => n.toString(),
              myUid: 'user',
            ))))));
    repo.updates.add(rows);
    await tester.pumpAndSettle();
    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    expect(find.text('Entry 15'), findsOneWidget);
    expect(find.text('Entry 8'), findsNothing);
    await tap(find.byTooltip('Next page'));
    expect(find.text('Entry 8'), findsOneWidget);
    await tap(find.byTooltip('Next page'));
    expect(find.text('Entry 0'), findsOneWidget);
    repo.updates.add(rows.take(9).toList());
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    await tap(find.text('Contributed (5)'));
    expect(find.text('Entry 8'), findsOneWidget);
    expect(find.text('Entry 7'), findsNothing);
    expect(find.byTooltip('Next page'), findsNothing);
  });
}

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/data/models/transaction_model.dart';
import 'package:meme_app/data/repositories/transaction_repository.dart';
import 'package:meme_app/data/repositories/user_repository.dart';
import 'package:meme_app/features/feed/controllers/feed_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('A stalled feed refresh ends and the next refresh can succeed',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final transactions = _Transactions();
    final feed = FeedController(
      transactionRepository: transactions,
      userRepository: _Users(),
    );
    addTearDown(feed.dispose);
    await feed.load('viewer');
    feed.feedTransactions = [_post('cached')];

    var finished = false;
    unawaited(feed.refresh().then((_) => finished = true));
    await tester.pump(const Duration(seconds: 12));

    expect(finished, isTrue);
    expect(feed.isLoading, isFalse);
    expect(feed.errorMessage, isNull);
    expect(feed.feedTransactions.single.id, 'cached');

    final retry = feed.refresh();
    transactions.requests.last.complete([_post('fresh')]);
    await retry;
    transactions.requests.first.complete([_post('stale')]);
    await tester.pump();
    expect(feed.feedTransactions.single.id, 'fresh');
  });
}

TransactionModel _post(String id) => TransactionModel.fromMap({
      'id': id,
      'userId': 'viewer',
      'createdAt': DateTime(2026, 1),
    });

class _Transactions extends Fake implements TransactionRepository {
  final requests = <Completer<List<TransactionModel>>>[];

  @override
  Future<List<TransactionModel>> fetchFeedPosts({
    required String viewerUid,
    required List<String> userIds,
    List<String> friendIds = const [],
  }) {
    final request = Completer<List<TransactionModel>>();
    requests.add(request);
    return request.future;
  }
}

class _Users extends Fake implements UserRepository {
  @override
  Stream<List<String>> streamFriendIds(String uid) => const Stream.empty();

  @override
  Stream<List<Map<String, dynamic>>> streamGroups(String uid) =>
      const Stream.empty();
}

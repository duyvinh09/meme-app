import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/services/post_publishing_service.dart';
import 'package:meme_app/data/models/transaction_model.dart';

void main() {
  testWidgets('a pending post uses the Feed card only on the Feed tab',
      (tester) async {
    final publishing = PostPublishingService.instance;
    addTearDown(() {
      publishing.dismiss();
      publishing.updateNavState(isCollapsed: false, currentTabIndex: 0);
    });
    final upload = Completer<TransactionModel?>();
    final draft = TransactionModel.fromMap({
      'id': 'local-post',
      'userId': 'author',
      'caption': 'A rainy evening',
      'privacy': 'private',
    });
    publishing.updateNavState(isCollapsed: false, currentTabIndex: 2);
    publishing.publishPost(draft: draft, uploadTask: () => upload.future);
    expect(publishing.uploadingTransaction, same(draft));
    expect(publishing.showInFeed, isTrue);

    publishing.updateNavState(isCollapsed: false, currentTabIndex: 0);
    expect(publishing.showInFeed, isFalse);
    expect(publishing.uploadingTransaction, same(draft));
    publishing.updateNavState(isCollapsed: false, currentTabIndex: 2);
    expect(publishing.showInFeed, isTrue);

    await tester.pump(const Duration(seconds: 3));
    upload.complete(null);
    await tester.pump();
    expect(publishing.uploadingTransaction, isNull);
    expect(publishing.isError, isTrue);
    expect(publishing.showInFeed, isFalse);
    publishing.dismiss();
  });
}

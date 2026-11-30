import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/features/capture/screens/preview_screen.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';

void main() {
  testWidgets('scan cycles inside the idle selector bounds', (tester) async {
    const entries = [
      (Icons.shopping_bag, 'Shopping'),
      (Icons.movie, 'Entertainment')
    ];
    Future<void> show(bool scanning) => tester.pumpWidget(MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Center(
              child: PreviewCategoryScanSlot(
            request: 1,
            entries: scanning ? entries : const [],
            selection: const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.more_horiz),
              Text('Other'),
              Icon(Icons.expand_more),
            ]),
          )),
        ));
    await show(false);
    final slot = find.byType(PreviewCategoryScanSlot);
    final bounds = tester.getRect(slot);
    await show(true);
    expect(find.text('Shopping'), findsOneWidget);
    expect(find.byIcon(Icons.expand_more).hitTestable(), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.getRect(slot), bounds);
    await tester.pump(const Duration(milliseconds: 430));
    expect(find.text('Entertainment'), findsOneWidget);
    expect(find.text('Shopping'), findsNothing);
    expect(tester.getRect(slot), bounds);
    await show(false);
    expect(find.byIcon(Icons.expand_more), findsOneWidget);
    expect(find.text('Entertainment'), findsNothing);
  });
}

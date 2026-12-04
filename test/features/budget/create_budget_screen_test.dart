import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/features/auth/controllers/auth_controller.dart';
import 'package:meme_app/features/budget/screens/create_budget_screen.dart';
import 'package:meme_app/features/profile/controllers/profile_controller.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';
import 'package:provider/provider.dart';

class _Auth extends ChangeNotifier implements AuthController {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  @override
  Null get user => null;
}

class _Profile extends ChangeNotifier implements ProfileController {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  @override
  String get currency => 'VND';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader('ProximaSoft')
          ..addFont(rootBundle.load('assets/fonts/ProximaSoft-Bold.ttf')))
        .load();
  });

  testWidgets(
      'Budget card edits its fields and switches scope on a narrow screen',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthController>(create: (_) => _Auth()),
        ChangeNotifierProvider<ProfileController>(create: (_) => _Profile()),
      ],
      child: MaterialApp(
        theme: ThemeData(fontFamily: 'ProximaSoft'),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const CreateBudgetScreen(),
      ),
    ));
    expect(tester.getCenter(find.text('Add Budget')).dx, 160);
    expect(find.text('Cancel'), findsNothing);
    expect(tester.getSize(find.byTooltip('Back')).width, 48);
    final categoryTiles = ['Food', 'Shopping', 'Transport', 'Entertainment'];
    final food = find.bySemanticsLabel('Food');
    final firstTile = tester.getRect(food);
    for (final name in categoryTiles) {
      final tile = find.bySemanticsLabel(name);
      expect(tester.getSize(tile), firstTile.size);
      expect(tester.getSize(tile).height, greaterThanOrEqualTo(44));
      final label = tester.widget<Text>(find.text(name));
      expect(label.maxLines, 1);
      expect(label.overflow, TextOverflow.ellipsis);
    }
    expect(tester.getTopLeft(find.bySemanticsLabel('Transport')).dy,
        firstTile.top);
    expect(tester.getTopLeft(find.bySemanticsLabel('Entertainment')).dx,
        firstTile.left);
    final periodButton = find.text('Monthly');
    final scopeButton = find.text('By category');
    final description = find.text('Day 1 – month end');
    expect(tester.getRect(description).top,
        greaterThanOrEqualTo(tester.getRect(periodButton).bottom));
    expect(tester.getCenter(scopeButton).dx,
        greaterThan(tester.getCenter(find.text('500k')).dx));
    expect(tester.getCenter(scopeButton).dy,
        greaterThan(tester.getRect(description).bottom));
    for (final label in ['500k', '1tr', '2tr', '5tr']) {
      expect(tester.getCenter(find.text(label)).dy,
          closeTo(tester.getCenter(scopeButton).dy, 1));
    }
    final periodAnchor = tester.getRect(
      find.ancestor(of: periodButton, matching: find.byType(InkWell)).first,
    );
    await tester.tap(periodButton);
    await tester.pumpAndSettle();
    final firstChoice =
        tester.getRect(find.byType(PopupMenuItem<String>).first);
    expect(firstChoice.top, greaterThanOrEqualTo(periodAnchor.bottom));
    expect(firstChoice.right, closeTo(periodAnchor.right, 1));
    expect(find.byIcon(Icons.check_rounded), findsWidgets);
    await tester.tap(find.text('Weekly'));
    await tester.pumpAndSettle();
    expect(find.text('Mon – Sun'), findsOneWidget);
    expect(description, findsNothing);
    final scopeTarget =
        find.ancestor(of: scopeButton, matching: find.byType(InkWell)).first;
    await tester.binding
        .setSurfaceSize(Size(320, tester.getRect(scopeTarget).bottom + 86));
    await tester.pumpAndSettle();
    final scopeAnchor = tester.getRect(scopeTarget);
    await tester.tap(scopeButton);
    await tester.pumpAndSettle();
    final lastChoice = tester.getRect(find.byType(PopupMenuItem<String>).last);
    expect(lastChoice.bottom, lessThanOrEqualTo(scopeAnchor.top));
    expect(lastChoice.right, closeTo(scopeAnchor.right, 1));
    await tester.tap(find.text('Category').last);
    await tester.pumpAndSettle();
    await tester.binding.setSurfaceSize(const Size(320, 640));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Travel');
    await tester.tap(find.text('500k'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<TextField>(find.byType(TextField).last).controller!.text,
        '500.000');
    await tester.tap(find.text('500k'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<TextField>(find.byType(TextField).last).controller!.text,
        '1.000.000');
    expect(find.text('10tr'), findsNothing);
    await tester.tap(scopeButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Total').last);
    await tester.pumpAndSettle();
    expect(find.text('Total'), findsOneWidget);
    expect(find.text('Travel'), findsOneWidget);
  }, semanticsEnabled: true);
}

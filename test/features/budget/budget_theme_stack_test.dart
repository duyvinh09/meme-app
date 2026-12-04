import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/theme/app_theme.dart';
import 'package:meme_app/core/widgets/receipt_reveal.dart';
import 'package:meme_app/data/models/budget_model.dart';
import 'package:meme_app/features/auth/controllers/auth_controller.dart';
import 'package:meme_app/features/budget/controllers/budget_controller.dart';
import 'package:meme_app/features/budget/screens/budget_screen.dart';
import 'package:meme_app/features/budget/widgets/budget_progress_row.dart';
import 'package:meme_app/features/profile/controllers/profile_controller.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader('ProximaSoft')
          ..addFont(rootBundle.load('assets/fonts/ProximaSoft-Bold.ttf')))
        .load();
  });

  testWidgets('Budget title and add button stay pinned on a small screen',
      (tester) async {
    await _mountBudget(tester, _Budgets(), size: const Size(320, 568));
    final title = find.text('Personal Budget');
    final add = find.byIcon(Icons.add_rounded).first;
    final titlePosition = tester.getTopLeft(title);
    final addPosition = tester.getCenter(add);
    final scroll =
        tester.widget<ListView>(find.byType(ListView).first).controller!;
    expect(scroll.position.maxScrollExtent, greaterThan(0));
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(title), titlePosition);
    expect(tester.getCenter(add), addPosition);
    expect(add.hitTestable(), findsOneWidget);
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(title), titlePosition);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Stack keeps every header and hides even the final menu',
      (tester) async {
    await _mountBudget(tester, _Budgets());
    final toggle = find.text('Personal Themes');
    expect(
        Theme.of(tester.element(find.text('Budget Overview')))
            .colorScheme
            .surface,
        const Color(0xFF141722));
    expect(Theme.of(tester.element(toggle)).colorScheme.surface,
        AppTheme.darkTheme.colorScheme.surface);
    final progress = find.byType(BudgetProgressRow);
    final menus = find.byIcon(Icons.more_vert_rounded);
    final last = find.text('Travel');
    Finder outlineFor(String name) => find
        .descendant(
          of: find.byKey(ValueKey(name)),
          matching: find.byWidgetPredicate((widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).border != null),
        )
        .first;
    final lastOutline = outlineFor('Travel');
    final expandedWidth = tester.getSize(lastOutline).width;
    final expandedHeadingX = tester.getTopLeft(toggle).dx;
    final expandedY = tester.getTopLeft(last).dy;
    expect(progress, findsNWidgets(3));
    final used = find.textContaining('Used:').first;
    await tester.tap(used);
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuItem<String>), findsNothing);
    await tester.tap(menus.first);
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuItem<String>), findsNWidgets(3));
    Navigator.of(tester.element(find.byType(PopupMenuItem<String>).first))
        .pop();
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(progress, findsNothing);
    expect(menus, findsNothing);
    expect(find.textContaining('Remaining'), findsNothing);
    expect(tester.getTopLeft(last).dy, lessThan(expandedY));
    final bottomCard = tester.widget<DecoratedBox>(lastOutline);
    final outline = bottomCard.decoration as BoxDecoration;
    expect(tester.getTopLeft(toggle).dx, expandedHeadingX);
    expect(tester.getSize(lastOutline).width, expandedWidth);
    for (final name in _names.take(_names.length - 1)) {
      final coveredOutline = outlineFor(name);
      expect(tester.getSize(coveredOutline).width, lessThan(expandedWidth));
      expect(tester.getSize(lastOutline).height,
          tester.getSize(coveredOutline).height);
      expect(tester.getCenter(coveredOutline).dx,
          tester.getCenter(lastOutline).dx);
    }
    expect(
      outline.borderRadius,
      const BorderRadius.all(Radius.circular(20)),
    );
    for (final name in _names) {
      expect(find.text(name).hitTestable(), findsOneWidget);
    }
    final middle = find.text('Sports');
    final stackedY = tester.getTopLeft(lastOutline).dy;
    await tester.tap(middle);
    await tester.pumpAndSettle();
    expect(progress, findsOneWidget);
    expect(menus, findsOneWidget);
    expect(tester.getTopLeft(lastOutline).dy, greaterThan(stackedY));
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(progress, findsOneWidget);
    expect(tester.getTopLeft(lastOutline).dy, closeTo(stackedY, 0.01));
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(progress, findsNothing);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(progress, findsNWidgets(3));
    expect(menus, findsNWidgets(3));
    expect(tester.getTopLeft(last).dy, closeTo(expandedY, 0.01));
  });

  testWidgets('Swipe reveals one delete action and waits for confirmation',
      (tester) async {
    final budgets = _Budgets();
    await _mountBudget(tester, budgets, user: _User());
    final first = find.text('Tuition');
    final second = find.text('Sports');
    final action = find.widgetWithText(TextButton, 'Delete');
    final resting = tester.getCenter(first);
    final row = find.byKey(const ValueKey('Tuition')).first;
    final corner = tester.getTopLeft(row) + const Offset(1, 1);
    await tester.tapAt(corner);
    for (final drag in [
      (corner, const Offset(-70, 0)),
      (resting, const Offset(0, -50)),
      (resting, const Offset(-30, -26)),
    ]) {
      final gesture = await tester.startGesture(drag.$1);
      await gesture.moveBy(drag.$2);
      await tester.pump();
      expect(action, findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
    }
    final toggle = find.text('Personal Themes');
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.drag(first, const Offset(-100, 0));
    await tester.pumpAndSettle();
    expect(action, findsNothing);
    await tester.tap(first);
    await tester.pumpAndSettle();
    await tester.drag(first, const Offset(-100, 0));
    await tester.pumpAndSettle();
    expect(action, findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(action, findsNothing);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.drag(first, const Offset(-28, 0));
    await tester.pumpAndSettle();
    expect(action, findsNothing);
    expect(tester.getCenter(first), resting);
    final drag = await tester.startGesture(resting);
    await drag.moveBy(const Offset(-46, 0));
    await tester.pump();
    expect(tester.getCenter(first).dx, lessThan(resting.dx));
    await drag.moveBy(const Offset(-138, 0));
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    await drag.up();
    await tester.pumpAndSettle();
    expect(action, findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(budgets.deletedIds, isEmpty);
    final openCard = tester.getCenter(first);
    final openButton = tester.getRect(action);
    final secondDrag = await tester.startGesture(openCard);
    await secondDrag.moveBy(const Offset(-100, 0));
    await tester.pump();
    final shift = tester.getCenter(first).dx - openCard.dx;
    expect(shift, lessThan(0));
    expect(tester.getRect(action), openButton.shift(Offset(shift, 0)));
    expect(find.byType(AlertDialog), findsNothing);
    await secondDrag.up();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.getCenter(first, warnIfMissed: false).dx, openCard.dx);
    expect(budgets.deletedIds, isEmpty);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(action, findsNothing);
    expect(tester.getCenter(first), resting);
    await tester.drag(first, const Offset(-115, 0));
    await tester.pumpAndSettle();
    await tester.dragFrom(tester.getCenter(first), const Offset(115, 0));
    await tester.pumpAndSettle();
    expect(action, findsNothing);
    await tester.drag(first, const Offset(-115, 0));
    await tester.pumpAndSettle();
    await tester.tap(second);
    await tester.pumpAndSettle();
    expect(action, findsNothing);
    await tester.drag(first, const Offset(-115, 0));
    await tester.pumpAndSettle();
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.text('Delete the budget “Tuition”? Transactions will be kept.'),
        findsOneWidget);
    expect(budgets.deletedIds, isEmpty);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(budgets.deletedIds, isEmpty);
    await tester.tap(find.byIcon(Icons.more_vert_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete budget'));
    await tester.pumpAndSettle();
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(budgets.deletedIds, ['Tuition']);
  });

  testWidgets('topic bars replay on tab entry and survive unrelated rebuilds',
      (tester) async {
    final active = ValueNotifier(false);
    addTearDown(active.dispose);
    await _mountBudget(tester, _Budgets(), active: active);
    double progress() => tester
        .widget<LinearProgressIndicator>(
            find.byType(LinearProgressIndicator).first)
        .value!;
    active.value = true;
    await tester.pump();
    expect(progress(), 0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    expect(progress(), allOf(greaterThan(0), lessThan(.25)));
    await tester.pumpAndSettle();
    expect(progress(), .25);
    await tester.pump();
    expect(progress(), .25);
    active.value = false;
    await tester.pump();
    active.value = true;
    await tester.pump();
    expect(progress(), 0);
    await tester.pumpAndSettle();
    expect(progress(), .25);
  });

  for (final (limit, spent, label, fill) in [
    (0.0, 20.0, '0%', 0.0),
    (100.0, 6.0, '6%', .06),
    (1.0, 3000000.0, '300000000%', 1.0),
  ]) {
    testWidgets('Overview slides from its card and formats $label',
        (tester) async {
      await _mountBudget(tester, _Budgets(limit: limit, spent: spent));
      final sheet = find.byType(ReceiptReveal);
      final toggle = find.descendant(
          of: find.byType(AnimatedRotation),
          matching: find.byIcon(Icons.north_east_rounded));
      final below = find.text('Personal Themes');
      final startY = tester.getTopLeft(below).dy;
      expect(tester.getSize(sheet).height, 0);
      await tester.tap(toggle);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final partial = tester.getRect(sheet);
      expect(partial.height, greaterThan(0));
      expect(
          tester.getTopLeft(below).dy - startY, closeTo(partial.height, .01));
      final percent = find.descendant(of: sheet, matching: find.text(label));
      final heading =
          find.descendant(of: sheet, matching: find.text('Budget Overview'));
      final partialLabelY = tester.getTopLeft(heading).dy;
      if (spent > 0 && limit > 0) expect(percent, findsNothing);
      await tester.pumpAndSettle();
      final fullHeight = tester.getSize(sheet).height;
      expect(fullHeight, greaterThan(partial.height));
      final title =
          find.descendant(of: sheet, matching: find.text('Budget Overview'));
      expect(tester.getTopLeft(title).dy, greaterThan(partialLabelY));
      expect(tester.getTopRight(percent).dx,
          lessThan(tester.getTopLeft(title).dx));
      expect(
          tester
              .widget<LinearProgressIndicator>(find
                  .descendant(
                      of: sheet, matching: find.byType(LinearProgressIndicator))
                  .first)
              .value,
          fill);
      await tester.tap(toggle);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.getSize(sheet).height,
          allOf(greaterThan(0), lessThan(fullHeight)));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(below).dy, startY);
      expect(percent, findsNothing);
    });
  }
}

Future<void> _mountBudget(WidgetTester tester, _Budgets budgets,
    {User? user,
    ValueNotifier<bool>? active,
    Size size = const Size(360, 900)}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthController>(create: (_) => _Auth(user)),
      ChangeNotifierProvider<ProfileController>(create: (_) => _Profile()),
      ChangeNotifierProvider<BudgetController>(create: (_) => budgets),
    ],
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: active == null
          ? const BudgetScreen()
          : ValueListenableBuilder<bool>(
              valueListenable: active,
              builder: (_, visible, __) => BudgetScreen(isActive: visible),
            ),
    ),
  ));
  await tester.pumpAndSettle();
}

const _names = ['Tuition', 'Sports', 'Travel'];

class _Budgets extends ChangeNotifier implements BudgetController {
  _Budgets({this.limit = 100000, this.spent = 25000});
  final double limit;
  final double spent;
  final deletedIds = <String>[];
  @override
  void load(String uid) {}
  @override
  Future<void> deleteBudget({
    required String uid,
    required String budgetId,
  }) async {
    deletedIds.add(budgetId);
  }

  @override
  late final budgets = [
    for (final name in _names)
      BudgetModel(
        id: name,
        userId: 'test',
        name: name,
        nameEn: name,
        iconCodePoint: Icons.school.codePoint,
        colorHex: '#5599CC',
        limitAmount: limit,
        spentAmount: spent,
        isDefault: false,
        createdAt: DateTime(2026, 1),
        period: 'monthly',
        budgetType: 'category',
      ),
  ];
  @override
  bool get isLoading => false;
  @override
  String? get errorMessage => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth extends ChangeNotifier implements AuthController {
  _Auth(this.user);
  @override
  final User? user;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _User extends Fake implements User {
  @override
  String get uid => 'test';
}

class _Profile extends ChangeNotifier implements ProfileController {
  @override
  Null get user => null;
  @override
  String get currency => 'VND';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

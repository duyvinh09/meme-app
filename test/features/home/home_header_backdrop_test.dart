import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/theme/app_theme.dart';
import 'package:meme_app/features/home/widgets/balance_card.dart';
import 'package:meme_app/features/home/widgets/home_header_backdrop.dart';
import 'package:meme_app/features/profile/controllers/profile_controller.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';
import 'package:provider/provider.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('Home action borders are visible in ${brightness.name} mode',
        (tester) async {
      await tester.pumpWidget(ChangeNotifierProvider<ProfileController>(
        create: (_) => _BalanceProfile(),
        child: MaterialApp(
          theme: brightness == Brightness.dark
              ? AppTheme.darkTheme
              : ThemeData.light(),
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const Scaffold(body: BalanceCard(transactions: [])),
        ),
      ));
      await tester.pumpAndSettle();
      final search = find.byIcon(Icons.search_rounded);
      final button = find
          .ancestor(
              of: search,
              matching: find.byWidgetPredicate((widget) =>
                  widget is Container &&
                  (widget.decoration as BoxDecoration?)?.shape ==
                      BoxShape.circle))
          .first;
      final decoration =
          tester.widget<Container>(button).decoration! as BoxDecoration;
      final border = decoration.border! as Border;
      expect(tester.getSize(button), const Size.square(38));
      expect(border.top.width, 1);
      expect(border.top.color, isNot(decoration.color));
      final day = find.byKey(const ValueKey(SummaryPeriod.day));
      final month = find.byKey(const ValueKey(SummaryPeriod.month));
      await tester.tap(find.text('Month'));
      await tester.pump();
      expect(month, findsOneWidget);
      expect(day, findsNothing);
      await tester.tap(find.text('Day'));
      await tester.pumpAndSettle();
      expect(day, findsOneWidget);
      expect(month, findsNothing);
    });
  }
  testWidgets('Header tint follows scroll distance in both directions',
      (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: [
        ListView(controller: scroll, children: const [SizedBox(height: 1600)]),
        HomeHeaderBackdrop(
            scroll: scroll,
            background: Colors.white,
            child: const Text('MeMe')),
      ]),
    ));
    Future<double> tintAt(double offset) async {
      scroll.jumpTo(offset);
      await tester.pump();
      final filter = find.byType(BackdropFilter);
      expect(tester.widget<BackdropFilter>(filter).enabled, offset > 0);
      return tester
          .widget<ColoredBox>(
              find.descendant(of: filter, matching: find.byType(ColoredBox)))
          .color
          .a;
    }

    expect(await tintAt(0), 0);
    expect(await tintAt(3), inExclusiveRange(0, 0.02));
    final midpoint = await tintAt(36);
    expect(midpoint, closeTo(0.36, 0.01));
    expect(await tintAt(72), closeTo(0.72, 0.001));
    expect(await tintAt(100), closeTo(0.72, 0.001));
    expect(await tintAt(36), midpoint);
    expect(await tintAt(50), greaterThan(midpoint));
    expect(await tintAt(0), 0);
  });
}

class _BalanceProfile extends ChangeNotifier implements ProfileController {
  @override
  String get currency => 'VND';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

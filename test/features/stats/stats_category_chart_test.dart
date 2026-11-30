import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/theme/app_theme.dart';
import 'package:meme_app/core/utils/currency_formatter.dart';
import 'package:meme_app/data/models/transaction_model.dart';
import 'package:meme_app/features/auth/controllers/auth_controller.dart';
import 'package:meme_app/features/profile/controllers/profile_controller.dart';
import 'package:meme_app/features/stats/controllers/stats_controller.dart';
import 'package:meme_app/features/stats/screens/category_detail_screen.dart';
import 'package:meme_app/features/stats/screens/stats_screen.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';
import 'package:provider/provider.dart';

const _expenses = {
  'Category A': 300.0,
  'Category B': 250.0,
  'Category C': 200.0,
  'Category D': 150.0,
  'Category E': 99.0,
  'A long custom category for very small purchases': 1.0,
};

void main() {
  testWidgets(
      'Map distinguishes invalid coordinates from missing Android setup',
      (tester) async {
    const channel = MethodChannel('com.duyvinh09.memeapp/maps');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) async => false,
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    final stats = _Stats([
      _expense('Food', 100, DateTime.now())
          .copyWith(latitude: 91, longitude: 10),
    ]);
    await _ChartRobot.mount(tester,
        width: 360, textScale: 1, controller: stats);
    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();
    expect(find.text('No map data yet'), findsOneWidget);
    stats.replaceTransactions([
      stats.transactions.single.copyWith(latitude: 10.77, longitude: 106.7),
    ]);
    await tester.pumpAndSettle();
    expect(find.textContaining('Map setup is missing'), findsOneWidget);
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader('ProximaSoft')
          ..addFont(rootBundle.load('assets/fonts/ProximaSoft-Bold.ttf')))
        .load();
  });

  testWidgets('Category detail restores its own color on a dark screen',
      (tester) async {
    await _ChartRobot.mount(
      tester,
      width: 360,
      textScale: 1,
      theme: AppTheme.darkTheme,
      expenses: const {'Giải trí': 82000, 'Di chuyển': 610000},
    );
    await tester.scrollUntilVisible(find.text('Expense Details'), 300,
        scrollable: find.byType(Scrollable).first);
    for (final (name, accent) in [
      ('Entertainment', const Color(0xFFEC4899)),
      ('Transport', const Color(0xFF388AF6)),
    ]) {
      final row = find.text(name).last;
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      final detail = find.byType(CategoryDetailScreen);
      final scaffold =
          find.descendant(of: detail, matching: find.byType(Scaffold));
      expect(tester.widget<Scaffold>(scaffold).backgroundColor, Colors.black);
      final card = find.descendant(
        of: detail,
        matching: find.byWidgetPredicate((widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).gradient is LinearGradient),
      );
      final gradient =
          (tester.widget<Container>(card).decoration as BoxDecoration).gradient!
              as LinearGradient;
      expect(gradient.colors, [accent, Color.lerp(accent, Colors.black, .35)]);
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('Period selector stays above the card when changing modes',
      (tester) async {
    await _ChartRobot.mount(tester, width: 320, textScale: 1);
    final month = find
        .ancestor(
            of: find.text('Month'), matching: find.byType(AnimatedContainer))
        .first;
    final year = find
        .ancestor(
            of: find.text('Year'), matching: find.byType(AnimatedContainer))
        .first;
    LinearGradient? fill(Finder tab) =>
        (tester.widget<AnimatedContainer>(tab).decoration as BoxDecoration)
            .gradient as LinearGradient?;
    expect(tester.getTopLeft(month).dy, tester.getTopLeft(year).dy);
    expect(fill(month), isNotNull);
    expect(fill(year), isNull);
    await tester.tap(year);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(year).dy, tester.getTopLeft(month).dy);
    expect(fill(year), isNotNull);
    expect(fill(month), isNull);
    expect(find.text('Year ${DateTime.now().year}'), findsWidgets);
    await tester.tap(month);
    await tester.pumpAndSettle();
    expect(fill(month), isNotNull);
  });

  testWidgets('Monthly comparison opens initially and restores its range',
      (tester) async {
    await _ChartRobot.mount(tester, width: 360, textScale: 1);
    final month = find.text('Month');
    final strings = AppLocalizations.of(tester.element(month))!;
    final now = DateTime.now();
    final period = find.text(strings.monthYear(now.month, now.year)).first;
    expect(tester.getCenter(month).dy, lessThan(tester.getCenter(period).dy));
    expect(tester.getCenter(period).dy,
        lessThan(tester.getCenter(find.text(strings.expense).first).dy));
    final title = find.text('Monthly comparison');
    expect(find.byType(BarChart), findsOneWidget);
    await tester.tap(find.text('3 months'));
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(find.byType(BarChart), findsNothing);
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(tester.widget<BarChart>(find.byType(BarChart)).data.barGroups,
        hasLength(3));
  });

  testWidgets('Expense summary opens each category for the selected period',
      (tester) async {
    await _ChartRobot.mount(tester, width: 760, textScale: 1);
    final scrollable = find.byType(Scrollable).first;
    final header = find.text('Total Expense').last;
    final overview = find
        .ancestor(
          of: header,
          matching: find.byWidgetPredicate(
            (w) => w is Material && w.shape is RoundedRectangleBorder,
          ),
        )
        .first;
    await tester.scrollUntilVisible(find.text('Expense Details'), 300,
        scrollable: scrollable);
    expect(
        find.descendant(
            of: overview,
            matching: find.text(
              AppCurrencyFormatter.formatFromVnd(
                  amountVnd: 1000, currency: 'VND'),
            )),
        findsOneWidget);
    for (final category in _expenses.keys) {
      final row = find.descendant(of: overview, matching: find.text(category));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      expect(row.hitTestable(), findsOneWidget);
      await tester.tap(row);
      await tester.pumpAndSettle();
      final detail = tester
          .widget<CategoryDetailScreen>(find.byType(CategoryDetailScreen));
      expect(detail.category, category);
      expect(detail.type, 'expense');
      expect(detail.transactions.single.amount, _expenses[category]);
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
      await tester.pumpAndSettle();
    }
  });
  testWidgets('Compact chart starts collapsed and toggles its full legend',
      (tester) async {
    final chart = await _ChartRobot.mount(tester, width: 360, textScale: 1);
    expect(chart.sliceColors, hasLength(_expenses.length));
    expect(chart.leaderColors(), chart.sliceColors.take(4).toList());
    expect(find.byType(BarChart), findsOneWidget);
    final toggle = find.text('Category breakdown');
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.expand_more, skipOffstage: false), findsWidgets);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(
        find.byType(LinearProgressIndicator), findsNWidgets(_expenses.length));
    for (final category in _expenses.keys) {
      expect(find.text(category), findsWidgets);
    }
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.expand_less), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('Selecting a donut slice shows its branch', (tester) async {
    final chart = await _ChartRobot.mount(tester, width: 760, textScale: 1);
    final pie = find.byType(PieChart);
    await tester.ensureVisible(pie);
    await tester.pumpAndSettle();
    final center = tester.getCenter(pie);
    await tester.tapAt(center + const Offset(50, -38));
    await tester.pumpAndSettle();
    expect(chart.leaderColors(), [chart.sliceColors.first]);
    await tester.tapAt(center);
    await tester.pumpAndSettle();
    expect(chart.leaderColors(), chart.sliceColors.take(4).toList());
  });
}

class _ChartRobot {
  _ChartRobot(this.tester, this.expenses);

  final WidgetTester tester;
  final Map<String, double> expenses;

  static Future<_ChartRobot> mount(
    WidgetTester tester, {
    required double width,
    required double textScale,
    Map<String, double> expenses = _expenses,
    ThemeData? theme,
    _Stats? controller,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 1700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime.now();
    final stats = controller ??
        _Stats([
          for (final entry in expenses.entries)
            _expense(entry.key, entry.value, now),
          _expense(
              'Previous month only', 80, DateTime(now.year, now.month - 1)),
        ]);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthController>(create: (_) => _Auth()),
          ChangeNotifierProvider<ProfileController>(create: (_) => _Profile()),
          ChangeNotifierProvider<StatsController>(create: (_) => stats),
        ],
        child: MaterialApp(
          theme: theme,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const StatsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return _ChartRobot(tester, expenses);
  }

  List<int> leaderColors() {
    final pie = find.byType(PieChart);
    final stack = tester.element(pie).findAncestorWidgetOfExactType<Stack>()!;
    final painter = find.descendant(
      of: find.byWidget(stack),
      matching: find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter != null,
      ),
    );
    final canvas = TestRecordingCanvas();
    tester.widget<CustomPaint>(painter).painter!.paint(
          canvas,
          tester.getSize(painter),
        );
    return [
      for (final event in canvas.invocations)
        if (event.invocation.memberName == #drawPath)
          (event.invocation.positionalArguments[1] as Paint).color.toARGB32(),
    ];
  }

  List<int> get sliceColors => [
        for (final slice
            in tester.widget<PieChart>(find.byType(PieChart)).data.sections)
          slice.color.toARGB32(),
      ];
}

TransactionModel _expense(String category, double amount, DateTime date) =>
    TransactionModel(
      id: category,
      userId: 'test',
      amount: amount,
      type: 'expense',
      category: category,
      caption: '',
      note: '',
      imageUrl: '',
      createdAt: date,
      locationName: '',
      sharedToFeed: false,
      privacy: 'private',
    );

class _Auth extends ChangeNotifier implements AuthController {
  @override
  Null get user => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Profile extends ChangeNotifier implements ProfileController {
  @override
  ThemeMode get themeMode => ThemeMode.system;

  @override
  String get currency => 'VND';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Stats extends ChangeNotifier implements StatsController {
  _Stats(this.transactions);

  @override
  List<TransactionModel> transactions;

  void replaceTransactions(List<TransactionModel> value) {
    transactions = value;
    notifyListeners();
  }

  @override
  bool get isLoading => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

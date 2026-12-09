import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
// Uses the platform interface already bundled by google_maps_flutter.
// ignore: depend_on_referenced_packages
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:meme_app/core/utils/currency_formatter.dart';
import 'package:meme_app/core/widgets/group_expense_badge.dart';
import 'package:meme_app/data/models/transaction_model.dart';
import 'package:meme_app/data/repositories/transaction_repository.dart';
import 'package:meme_app/features/profile/models/group_expense_timeline.dart';
import 'package:meme_app/features/profile/widgets/group_expense_map_section.dart';
import 'package:meme_app/features/profile/widgets/group_expense_playback_map.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';
import 'package:provider/provider.dart';

void main() {
  test(
      'keeps chronological totals and combines repeat stops without inventing locations',
      () {
    final timeline = GroupExpenseTimeline([
      _transaction('e',
          day: 5, amount: 30000, latitude: 16.01, longitude: 108.21),
      _transaction('c', day: 3, amount: 5000, latitude: 91, longitude: 108),
      _transaction('d',
          day: 4, amount: 24000, latitude: 16.03, longitude: 108.23),
      _transaction('a',
          day: 1, amount: 19000, latitude: 16.01001, longitude: 108.21),
      _transaction('b', day: 2, amount: 10000),
      _transaction('deposit', day: 2, amount: 100000, type: 'income'),
      _transaction('personal', day: 1, amount: 110000, privacy: 'private'),
    ]);

    expect(timeline.transactions.map((transaction) => transaction.id),
        ['a', 'b', 'c', 'd', 'e']);
    final start = timeline.frameAt(0);
    expect(start.total, 0);
    expect(start.path, isEmpty);

    final withoutLocation = timeline.frameAt(3);
    expect(withoutLocation.total, 34000);
    expect(withoutLocation.activeLocation, isNull);
    expect(withoutLocation.path, hasLength(1));

    final finalFrame = timeline.frameAt(5);
    expect(finalFrame.total, 88000);
    expect(finalFrame.path, hasLength(3));
    expect(finalFrame.path.first, finalFrame.path.last);
    expect(finalFrame.locations, hasLength(2));
    expect(finalFrame.activeLocation?.count, 2);
    expect(finalFrame.activeLocation?.amount, 49000);

    final rewound = timeline.frameAt(1);
    expect(rewound.total, 19000);
    expect(rewound.activeLocation?.count, 1);
    expect(rewound.path, hasLength(1));
  });

  testWidgets('filters expenses by month, year, and all time before replay',
      (tester) async {
    final repository = await _mountGroupMap(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(repository.requestedGroup, 'group-id');
    repository.updates.add([
      _transaction('b', day: 2, amount: 24000, groupName: 'Weekend group'),
      _transaction('a', day: 1, amount: 19000),
      _transaction('old', month: 11, day: 29, amount: 77000),
      _transaction('previous-year', year: 2025, day: 31, amount: 61000),
      _transaction('deposit',
          month: 11, day: 30, amount: 87000, type: 'income'),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('Spending map'), findsOneWidget);
    expect(find.text('Group activity'), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(find.text('2/2'), findsOneWidget);
    expect(find.text('Weekend group'), findsOneWidget);
    expect(find.text(_money(43000)), findsOneWidget);
    await tester.tap(find.text('Dec 2026'));
    await tester.pumpAndSettle();
    expect(find.text('Select period'), findsOneWidget);
    await tester.tap(find.text('Nov 2026'));
    await tester.pumpAndSettle();
    expect(find.text('1/1'), findsOneWidget);
    expect(find.text(_money(77000)), findsOneWidget);
    await tester.tap(find.text('Nov 2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Year 2026'));
    await tester.pumpAndSettle();
    expect(find.text('3/3'), findsOneWidget);
    expect(find.text(_money(120000)), findsOneWidget);
    await tester.tap(find.text('Year 2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All time'));
    await tester.pumpAndSettle();
    expect(find.text('4/4'), findsOneWidget);
    expect(find.text(_money(181000)), findsOneWidget);
    await tester.tap(find.text('All time'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dec 2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Replay from the start'));
    await tester.pump();
    expect(find.text('0/2'), findsOneWidget);
    expect(find.byType(GroupExpenseBadge), findsNothing);
    expect(find.text(_money(0)), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 460));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('1/2'), findsOneWidget);
    expect(find.text(_money(19000)), findsNothing);
    expect(find.text('Expense without coordinates'), findsOneWidget);
    expect(find.text('Group'), findsOneWidget);

    await tester.tap(find.byTooltip('Pause'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text(_money(19000)), findsOneWidget);

    final slider = tester.widget<Slider>(find.byType(Slider));
    slider.onChanged!(2);
    await tester.pumpAndSettle();
    expect(find.text('2/2'), findsOneWidget);
    expect(find.text(_money(43000)), findsOneWidget);

    await tester.tap(find.byTooltip('Replay from the start'));
    await tester.pump();
    expect(find.text('0/2'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('focuses separated areas and switches areas when seeking',
      (tester) async {
    const channel = MethodChannel('com.duyvinh09.memeapp/maps');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => false);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final repository = await _mountGroupMap(tester);
    repository.updates.add([
      _transaction('a',
          day: 1,
          amount: 60000,
          latitude: 16.06,
          longitude: 108.22,
          locationName: 'Da Nang'),
      _transaction('b',
          day: 2, amount: 15000, latitude: 16.15, longitude: 108.16),
      _transaction('c',
          day: 3,
          amount: 90000,
          latitude: 21.03,
          longitude: 105.85,
          locationName: 'Ha Noi'),
      _transaction('d', day: 4, amount: 5000),
    ]);
    await tester.pumpAndSettle();

    GroupExpensePlaybackMap map() =>
        tester.widget(find.byType(GroupExpensePlaybackMap));
    expect(map().timeline.areas.map((area) => area.total), [75000, 90000]);
    expect(find.text('Area 2'), findsOneWidget);
    await tester.tap(find.text('Area 2'));
    await tester.pumpAndSettle();
    expect(find.text('Ha Noi'), findsOneWidget);
    await tester.tap(find.text('Da Nang'));
    await tester.pumpAndSettle();
    expect(map().areaIndex, 0);
    expect(map().frame.total, 170000);
    expect(find.text('2 expenses · ${_money(75000)}'), findsOneWidget);

    await tester.tap(find.text('Area 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All areas'));
    await tester.pumpAndSettle();
    expect(map().areaIndex, isNull);

    final slider = tester.widget<Slider>(find.byType(Slider));
    slider.onChanged!(1);
    await tester.pumpAndSettle();
    expect(map().areaIndex, 0);
    slider.onChanged!(3);
    await tester.pumpAndSettle();
    expect(map().areaIndex, 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('the read-only map leaves vertical swipes to the group page',
      (tester) async {
    const channel = MethodChannel('com.duyvinh09.memeapp/maps');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => true);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final previousPlatform = GoogleMapsFlutterPlatform.instance;
    GoogleMapsFlutterPlatform.instance = _MapWithoutNativeView();
    addTearDown(() => GoogleMapsFlutterPlatform.instance = previousPlatform);

    final repository = await _mountGroupMap(tester);
    tester.view.physicalSize = const Size(390, 480);
    repository.updates.add([
      _transaction('located',
          day: 1, amount: 19000, latitude: 16.06, longitude: 108.22),
    ]);
    await tester.pumpAndSettle();

    final map = find.byType(GoogleMap);
    final config = tester.widget<GoogleMap>(map);
    expect(config.onTap, isNull);
    expect(config.scrollGesturesEnabled, isFalse);
    expect(config.zoomGesturesEnabled, isFalse);
    expect(config.webCameraControlEnabled, isFalse);
    expect(config.webGestureHandling, WebGestureHandling.none);

    final page = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(page.position.pixels, 0);
    await tester.dragFrom(tester.getRect(map).center, const Offset(0, -160));
    await tester.pumpAndSettle();
    expect(page.position.pixels, greaterThan(0));
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}

Future<_Transactions> _mountGroupMap(WidgetTester tester) async {
  final repository = _Transactions();
  addTearDown(repository.updates.close);
  tester.view.physicalSize = const Size(390, 780);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    Provider<TransactionRepository>.value(
      value: repository,
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('en'),
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: GroupExpenseMapSection(
                    groupId: 'group-id', currency: 'VND'),
              ),
              SliverToBoxAdapter(child: Text('Group activity')),
            ],
          ),
        ),
      ),
    ),
  );
  return repository;
}

String _money(double amount) =>
    AppCurrencyFormatter.formatFromVnd(amountVnd: amount, currency: 'VND');

TransactionModel _transaction(
  String id, {
  required int day,
  required double amount,
  int year = 2026,
  int month = 12,
  double? latitude,
  double? longitude,
  String type = 'expense',
  String privacy = 'group',
  String locationName = '',
  String? groupName,
}) =>
    TransactionModel.fromMap({
      'id': id,
      'amount': amount,
      'type': type,
      'privacy': privacy,
      'category': 'Food',
      'createdAt': DateTime(year, month, day),
      'locationName': locationName,
      'groupName': groupName,
      'latitude': latitude,
      'longitude': longitude,
    });

class _Transactions extends Fake implements TransactionRepository {
  final updates = StreamController<List<TransactionModel>>.broadcast();
  String? requestedGroup;

  @override
  Stream<List<TransactionModel>> streamGroupTransactions(String groupId) {
    requestedGroup = groupId;
    return updates.stream;
  }
}

class _MapWithoutNativeView extends GoogleMapsFlutterPlatform {
  @override
  Widget buildViewWithConfiguration(
    int creationId,
    PlatformViewCreatedCallback onPlatformViewCreated, {
    required MapWidgetConfiguration widgetConfiguration,
    MapConfiguration mapConfiguration = const MapConfiguration(),
    MapObjects mapObjects = const MapObjects(),
  }) =>
      const ColoredBox(color: Colors.transparent);
}

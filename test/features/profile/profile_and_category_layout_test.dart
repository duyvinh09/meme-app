import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/data/models/user_category_model.dart';
import 'package:meme_app/data/models/user_model.dart';
import 'package:meme_app/features/auth/controllers/auth_controller.dart';
import 'package:meme_app/features/profile/controllers/profile_controller.dart';
import 'package:meme_app/features/profile/controllers/user_category_controller.dart';
import 'package:meme_app/features/profile/screens/edit_profile_screen.dart';
import 'package:meme_app/features/profile/screens/manage_categories_screen.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader('ProximaSoft')
          ..addFont(rootBundle.load('assets/fonts/ProximaSoft-Bold.ttf')))
        .load();
  });

  Future<void> mount(WidgetTester tester, Widget screen) async {
    await tester.binding.setSurfaceSize(const Size(360, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthController>(create: (_) => _Auth()),
        ChangeNotifierProvider<ProfileController>(create: (_) => _Profile()),
        ChangeNotifierProvider<UserCategoryController>(
            create: (_) => _Categories()),
      ],
      child: MaterialApp(
        theme: ThemeData(fontFamily: 'ProximaSoft'),
        locale: const Locale('vi'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('Six default expense categories occupy two rows of three',
      (tester) async {
    await mount(tester, const ManageCategoriesScreen());
    final grid = find
        .ancestor(of: find.text('Di chuyển'), matching: find.byType(Wrap))
        .first;
    final labels = [
      'Ăn uống',
      'Mua sắm',
      'Di chuyển',
      'Giải trí',
      'Giáo dục',
      'Khác'
    ];
    final cells = tester.widget<Wrap>(grid).children;
    expect(cells, hasLength(6));
    final tops = <Offset>[];
    for (final (index, cell) in cells.indexed) {
      final tile = find.byWidget(cell);
      expect(find.descendant(of: tile, matching: find.text(labels[index])),
          findsOneWidget);
      tops.add(tester.getTopLeft(tile));
    }
    expect(tops[0].dy, tops[1].dy);
    expect(tops[1].dy, tops[2].dy);
    expect(tops[3].dy, greaterThan(tops[0].dy));
    for (var i = 0; i < 3; i++) {
      expect(tops[i + 3].dy, tops[3].dy);
      expect(tops[i + 3].dx, tops[i].dx);
    }
    final header = find
        .ancestor(
          of: find.text('Danh mục'),
          matching: find.byType(Row),
        )
        .first;
    expect(find.descendant(of: header, matching: find.text('Thêm danh mục')),
        findsNothing);
    await tester.tap(find.text('Tạo danh mục'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('The stored join date is a locked row below the email',
      (tester) async {
    await mount(tester, const EditProfileScreen());
    final label = find.text('Ngày tham gia');
    final row = find.ancestor(of: label, matching: find.byType(Row)).first;
    final expected = MaterialLocalizations.of(tester.element(label))
        .formatCompactDate(DateTime(2021, 3, 15));
    expect(find.descendant(of: row, matching: find.text(expected)),
        findsOneWidget);
    expect(
        find.descendant(
            of: row, matching: find.byIcon(Icons.lock_outline_rounded)),
        findsOneWidget);
    expect(tester.getCenter(label).dy,
        greaterThan(tester.getCenter(find.text('Email đăng nhập')).dy));
  });
}

class _Auth extends ChangeNotifier implements AuthController {
  @override
  Null get user => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Profile extends ChangeNotifier implements ProfileController {
  @override
  final user = UserModel(
      uid: 'test',
      name: 'MeMe',
      username: 'meme',
      email: 'user@example.test',
      avatarUrl: '',
      currency: 'VND',
      language: 'vi',
      themeMode: 'system',
      currentStreak: 0,
      bestStreak: 0,
      createdAt: DateTime(2021, 3, 15),
      lastActiveDate: DateTime(2026));
  @override
  bool get isSaving => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Categories extends ChangeNotifier implements UserCategoryController {
  @override
  List<UserCategoryModel> categoriesForExpense() => [];
  @override
  List<UserCategoryModel> categoriesForIncome() => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

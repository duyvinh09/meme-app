import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/services/avatar_color_store.dart';
import 'package:meme_app/core/widgets/custom_text_field.dart';
import 'package:meme_app/data/models/user_category_model.dart';
import 'package:meme_app/data/models/user_model.dart';
import 'package:meme_app/features/auth/controllers/auth_controller.dart';
import 'package:meme_app/features/profile/controllers/profile_controller.dart';
import 'package:meme_app/features/profile/controllers/user_category_controller.dart';
import 'package:meme_app/features/profile/screens/edit_profile_screen.dart';
import 'package:meme_app/features/profile/screens/manage_categories_screen.dart';
import 'package:meme_app/features/profile/widgets/avatar_with_frame.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Colliding avatar colors remain distinct after reloading preferences',
      () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    const first = 'account--vx4h9p';
    const second = 'account--1vq2fg';
    expect(AvatarColorStore.background(first),
        AvatarColorStore.background(second));
    AvatarColorStore.current = AvatarColorStore(preferences);
    addTearDown(() => AvatarColorStore.current = null);
    final firstColor = AvatarColorStore.background(first);
    final secondColor = AvatarColorStore.background(second);
    expect(firstColor, isNot(secondColor));
    await Future<void>.delayed(Duration.zero);
    AvatarColorStore.current = AvatarColorStore(preferences);
    expect(AvatarColorStore.background(second), secondColor);
    expect(AvatarColorStore.background(first), firstColor);
  });
  test('Username input lowercases pasted text and preserves the selection', () {
    const pasted = TextEditingValue(
      text: ' DuyVinh_09 ',
      selection: TextSelection.collapsed(offset: 8),
    );
    final formatted = usernameLowercaseFormatter.formatEditUpdate(
      TextEditingValue.empty,
      pasted,
    );
    expect(formatted.text, ' duyvinh_09 ');
    expect(formatted.selection, pasted.selection);
  });
  setUpAll(() async {
    await (FontLoader('ProximaSoft')
          ..addFont(rootBundle.load('assets/fonts/ProximaSoft-Bold.ttf')))
        .load();
  });

  testWidgets('Avatar initials stay centered at profile and compact sizes',
      (tester) async {
    for (final size in [110.0, 22.0]) {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(fontFamily: 'ProximaSoft'),
        home: Center(
          child: AvatarWithFrame(
            avatarUrl: '',
            name: size > 22 ? 'Vũ' : 'Nguyễn Văn An',
            size: size,
          ),
        ),
      ));
      final avatar = tester.getRect(find.byType(CircleAvatar));
      final label = tester.getRect(find.text(size > 22 ? 'V' : 'NA'));
      expect(label.center.dx, closeTo(avatar.center.dx, 0.01));
      expect(label.center.dy - avatar.center.dy, inInclusiveRange(0, 3));
      expect(avatar.contains(label.center), isTrue);
      expect(tester.takeException(), isNull);
    }
  });

  Future<void> mount(WidgetTester tester, Widget screen,
      {_Profile? profile,
      Locale locale = const Locale('vi'),
      double width = 360,
      double textScale = 1}) async {
    await tester.binding.setSurfaceSize(Size(width, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthController>(
          create: (_) => _Auth(profile == null ? null : _FirebaseUser()),
        ),
        ChangeNotifierProvider<ProfileController>(
            create: (_) => profile ?? _Profile()),
        ChangeNotifierProvider<UserCategoryController>(
            create: (_) => _Categories()),
      ],
      child: MaterialApp(
        theme: ThemeData(fontFamily: 'ProximaSoft'),
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> openEditor(WidgetTester tester, _Profile profile) async {
    await mount(tester, Builder(builder: (context) {
      return Scaffold(
        body: TextButton(
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => const EditProfileScreen()),
          ),
          child: const Text('Open editor'),
        ),
      );
    }), profile: profile);
    await tester.tap(find.text('Open editor'));
    await tester.pumpAndSettle();
  }

  testWidgets('A dirty profile asks before leaving and preserves the draft',
      (tester) async {
    await openEditor(tester, _Profile());
    await tester.enterText(find.byType(TextField), 'Tên mới');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Bỏ thay đổi chưa lưu?'), findsOneWidget);
    await tester.tap(find.text('Tiếp tục chỉnh sửa'));
    await tester.pumpAndSettle();
    expect(find.text('Tên mới'), findsWidgets);
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bỏ thay đổi'));
    await tester.pumpAndSettle();
    expect(find.text('Open editor'), findsOneWidget);
  });

  testWidgets('Profile save keeps the draft on failure and exits on success',
      (tester) async {
    final profile = _Profile();
    await openEditor(tester, profile);
    final field = find.byType(TextField);
    await tester.enterText(field, 'Tên mới');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu thay đổi'));
    await tester.pumpAndSettle();
    expect(find.text('Cập nhật hồ sơ thất bại'), findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, 'Tên mới');
    profile.saveOk = true;
    await tester.tap(find.text('Lưu thay đổi'));
    await tester.pumpAndSettle();
    expect(find.text('Đã lưu thay đổi'), findsOneWidget);
    expect(find.text('Open editor'), findsOneWidget);
    expect(find.text('Bỏ thay đổi chưa lưu?'), findsNothing);
  });

  testWidgets('The username row is read-only and does not mark a draft',
      (tester) async {
    await openEditor(tester, _Profile());
    final label = AppLocalizations.of(
      tester.element(find.byType(EditProfileScreen)),
    )!
        .usernameLabel;
    final row =
        find.ancestor(of: find.text(label), matching: find.byType(Row)).first;
    final username = find.descendant(of: row, matching: find.text('@meme'));
    final lock = find.descendant(
      of: row,
      matching: find.byIcon(Icons.lock_outline_rounded),
    );
    await tester.ensureVisible(username);
    expect(username, findsOneWidget);
    expect(lock, findsOneWidget);
    await tester.tap(username);
    await tester.tap(lock);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Open editor'), findsOneWidget);
    expect(find.text('Bỏ thay đổi chưa lưu?'), findsNothing);
  });

  testWidgets('Returning a changed field to its saved value clears the warning',
      (tester) async {
    await openEditor(tester, _Profile());
    final field = find.byType(TextField);
    await tester.enterText(field, 'Tên mới');
    await tester.pumpAndSettle();
    await tester.enterText(field, 'MeMe');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Open editor'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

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

  testWidgets('Default categories keep labels on one line in both languages',
      (tester) async {
    for (final (language, label) in [
      ('en', 'Entertainment'),
      ('vi', 'Giải trí'),
    ]) {
      await mount(
        tester,
        const ManageCategoriesScreen(),
        locale: Locale(language),
        width: 320,
        textScale: 1.25,
      );
      final grid = find
          .ancestor(
            of: find.text(label),
            matching: find.byType(Wrap),
          )
          .first;
      final tiles = tester.widget<Wrap>(grid).children;
      final first = tester.getSize(find.byWidget(tiles.first));
      for (final tile in tiles) {
        final finder = find.byWidget(tile);
        expect(tester.getSize(finder), first);
        final title = tester.widget<Text>(
          find.descendant(of: finder, matching: find.byType(Text)),
        );
        expect(title.maxLines, 1);
        expect(title.overflow, TextOverflow.ellipsis);
      }
      expect(tester.takeException(), isNull);
    }
  });
}

class _Auth extends ChangeNotifier implements AuthController {
  _Auth(this.user);

  @override
  final User? user;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FirebaseUser extends Fake implements User {
  @override
  String get uid => 'test';

  @override
  UserMetadata get metadata => UserMetadata(null, null);
}

class _Profile extends ChangeNotifier implements ProfileController {
  bool saveOk = false;

  @override
  Future<bool> updateProfile({
    required String uid,
    required String name,
    File? avatarFile,
    DateTime? dateOfBirth,
    bool updateDateOfBirth = false,
  }) async =>
      saveOk;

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

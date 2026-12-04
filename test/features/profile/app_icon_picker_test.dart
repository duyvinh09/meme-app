import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/features/profile/screens/app_icon_picker_screen.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Three-column picker changes selection only on success',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    const channel = MethodChannel('com.duyvinh09.memeapp/app_icon');
    final messenger = tester.binding.defaultBinaryMessenger;
    var succeed = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getCurrentIcon') return 'default';
      expect(call.arguments['icon'], 'icon1');
      return succeed;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.binding.setSurfaceSize(const Size(360, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('vi'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AppIconPickerScreen(),
    ));
    await tester.pumpAndSettle();
    final grid = tester.widget<GridView>(find.byType(GridView));
    expect(
        (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
            .crossAxisCount,
        3);
    final tile = find
        .ancestor(
            of: find.text('Vàng Neon'),
            matching: find.byType(AnimatedContainer))
        .first;
    Color borderColor() =>
        ((tester.widget<AnimatedContainer>(tile).decoration as BoxDecoration)
                .border! as Border)
            .top
            .color;
    final original = borderColor();
    final corner = tester.getTopLeft(tile) + const Offset(6, 6);
    await tester.tapAt(corner);
    await tester.pumpAndSettle();
    expect(borderColor(), original);
    succeed = true;
    await tester.tapAt(corner);
    await tester.pumpAndSettle();
    expect(borderColor(), isNot(original));
    expect(find.text('Đang dùng'), findsNothing);
  });
}

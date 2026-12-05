import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/theme/app_theme.dart';
import 'package:meme_app/features/auth/controllers/auth_controller.dart';
import 'package:meme_app/features/budget/controllers/budget_controller.dart';
import 'package:meme_app/features/capture/controllers/capture_controller.dart';
import 'package:meme_app/features/capture/models/camera_capture_mode.dart';
import 'package:meme_app/features/capture/models/receipt_scan_result.dart';
import 'package:meme_app/features/capture/controllers/receipt_scan_controller.dart';
import 'package:meme_app/features/capture/screens/preview_screen.dart';
import 'package:meme_app/features/capture/widgets/amount_calculator_keypad_sheet.dart';
import 'package:meme_app/features/capture/widgets/camera_mode_selector.dart';
import 'package:meme_app/features/capture/widgets/receipt_scan_feedback.dart';
import 'package:meme_app/features/profile/controllers/profile_controller.dart';
import 'package:meme_app/features/profile/controllers/user_category_controller.dart';
import 'package:meme_app/l10n/generated/app_localizations.dart';
import 'package:provider/provider.dart';

Widget app(Widget child, {bool english = false}) => MaterialApp(
    theme: english ? AppTheme.darkTheme : AppTheme.lightTheme,
    locale: Locale(english ? 'en' : 'vi'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)));

void main() {
  testWidgets('Receipt preview fills the amount and leaves the caption empty',
      (tester) async {
    const rawText = 'Chuyển thành công\nVND 30,000\nTới người nhận';
    await tester.pumpWidget(app(const Text('Camera route'), english: true));
    final navigator = Navigator.of(tester.element(find.text('Camera route')));
    final preview = navigator.push<void>(MaterialPageRoute<void>(
      builder: (_) => MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthController>(create: (_) => _ReceiptAuth()),
          ChangeNotifierProvider<BudgetController>(
              create: (_) => _ReceiptBudgets()),
          ChangeNotifierProvider<CaptureController>(
              create: (_) => _ReceiptCapture()),
          ChangeNotifierProvider<ProfileController>(
              create: (_) => _ReceiptProfile()),
          ChangeNotifierProvider<UserCategoryController>(
              create: (_) => _ReceiptCategories()),
        ],
        child: const PreviewScreen(
          imageFile: null,
          scanReceipt: true,
          receiptSnapshot: ReceiptScanSnapshot(
            result: ReceiptScanResult(
              amountVnd: 30000,
              recognizedText: rawText,
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('30.000'), findsOneWidget);
    final caption = tester.widget<TextField>(find.byType(TextField));
    expect(caption.controller?.text, isEmpty);
    expect(find.byType(ExpansionTile), findsNothing);
    expect(find.text('Retake receipt'), findsNothing);
    expect(tester.getSize(find.byType(ReceiptScanFeedback)), Size.zero);

    await tester.tap(find.text('30.000'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final confirm = find.descendant(
      of: find.byType(AmountCalculatorKeypadSheet),
      matching: find.byIcon(Icons.check_rounded),
    );
    await tester.tap(confirm.hitTestable());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('30.000').hitTestable(), findsOneWidget);

    final wand = find.byIcon(Icons.auto_fix_high_rounded);
    caption.controller!.text = 'Keep my draft';
    await tester.tap(wand);
    await tester.pumpAndSettle();
    expect(caption.controller!.text, 'Keep my draft');
    expect(find.textContaining('Could not suggest a caption'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.text('Retake'), findsOneWidget);
    final retake = find.byIcon(Icons.photo_camera_back_outlined);
    await tester.ensureVisible(retake);
    await tester.pumpAndSettle();
    await tester.tap(retake.hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Camera route'), findsOneWidget);
    await preview;
  });

  test('Bill is between photo/video and cannot use gallery or photobooth', () {
    expect(CameraCaptureMode.values, [
      CameraCaptureMode.photo,
      CameraCaptureMode.bill,
      CameraCaptureMode.video
    ]);
    expect(CameraCaptureMode.photo.allowsGallery, isTrue);
    expect(CameraCaptureMode.bill.allowsGallery, isFalse);
    expect(CameraCaptureMode.video.allowsGallery, isFalse);
    expect(CameraCaptureMode.bill.allowsPhotobooth, isFalse);
    expect(CameraCaptureMode.photo.allowsPhotobooth, isTrue);
    expect(CameraCaptureMode.video.allowsPhotobooth, isFalse);
  });
  testWidgets('Bill tab selects Bill without adding hover tooltips',
      (tester) async {
    CameraCaptureMode? selected;
    await tester.pumpWidget(app(CameraModeSelector(
        mode: CameraCaptureMode.photo,
        accent: Colors.blue,
        border: Colors.white24,
        onChanged: (mode) => selected = mode)));
    final bill = find.byIcon(CupertinoIcons.doc_text_viewfinder);
    expect(tester.getCenter(find.byIcon(CupertinoIcons.camera_fill)).dx,
        lessThan(tester.getCenter(bill).dx));
    expect(
        tester.getCenter(bill).dx,
        lessThan(
            tester.getCenter(find.byIcon(CupertinoIcons.videocam_fill)).dx));
    await tester.tap(bill);
    expect(selected, CameraCaptureMode.bill);
    expect(find.byType(Tooltip), findsNothing);
  });
  testWidgets('Busy or unsupported Bill mode cannot be selected',
      (tester) async {
    CameraCaptureMode? selected;
    await tester.pumpWidget(app(CameraModeSelector(
        mode: CameraCaptureMode.photo,
        accent: Colors.blue,
        border: Colors.white24,
        enabled: false,
        onChanged: (mode) => selected = mode)));
    await tester.tap(find.byIcon(CupertinoIcons.doc_text_viewfinder));
    expect(selected, isNull);
    await tester.pumpWidget(app(CameraModeSelector(
        mode: CameraCaptureMode.photo,
        accent: Colors.blue,
        border: Colors.white24,
        allowBill: false,
        onChanged: (mode) => selected = mode)));
    expect(find.byIcon(CupertinoIcons.doc_text_viewfinder), findsNothing);
  });
  for (final english in [false, true]) {
    testWidgets(
        'Receipt feedback states fit large text and support retry ($english)',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var retries = 0;
      for (final phase in [
        ReceiptScanPhase.loading,
        ReceiptScanPhase.ready,
        ReceiptScanPhase.failed
      ]) {
        await tester.pumpWidget(app(
            MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.7)),
                child: SingleChildScrollView(
                    child: ReceiptScanFeedback(
                        phase: phase,
                        result: phase == ReceiptScanPhase.ready
                            ? const ReceiptScanResult(
                                amountVnd: 100000,
                                recognizedText: 'OCR sample text',
                              )
                            : null,
                        onRetry: () => retries++))),
            english: english));
        final l10n = AppLocalizations.of(
            tester.element(find.byType(ReceiptScanFeedback)))!;
        if (phase == ReceiptScanPhase.failed) {
          expect(find.text(l10n.receiptFailed), findsOneWidget);
          expect(find.text(l10n.receiptAmountUnknown), findsNothing);
          expect(find.text(l10n.receiptCategoryUnknown), findsNothing);
        }
        if (phase == ReceiptScanPhase.loading) {
          expect(find.text(l10n.receiptReading), findsOneWidget);
        } else {
          final before = retries;
          await tester.ensureVisible(find.text(l10n.receiptRetry));
          await tester.pump();
          await tester.tap(find.text(l10n.receiptRetry));
          expect(retries, before + 1);
        }
        expect(find.byType(ExpansionTile), findsNothing);
        expect(find.text(l10n.receiptReviewHint), findsNothing);
        expect(find.text('OCR sample text'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });
  }
}

class _ReceiptAuth extends ChangeNotifier implements AuthController {
  @override
  Null get user => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ReceiptBudgets extends ChangeNotifier implements BudgetController {
  @override
  Null findBudgetByName(String name) => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ReceiptCapture extends ChangeNotifier implements CaptureController {
  @override
  bool get isSaving => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ReceiptProfile extends ChangeNotifier implements ProfileController {
  @override
  String get currency => 'VND';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ReceiptCategories extends ChangeNotifier
    implements UserCategoryController {
  @override
  Null findByName(String name) => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

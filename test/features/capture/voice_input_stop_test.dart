import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/core/services/voice_input_service.dart';
import 'package:meme_app/core/services/expense_parser.dart';
import 'package:meme_app/features/auth/controllers/auth_controller.dart';
import 'package:meme_app/features/capture/widgets/quick_voice_expense_sheet.dart';
import 'package:meme_app/features/profile/controllers/profile_controller.dart';
import 'package:provider/provider.dart';
// ignore: depend_on_referenced_packages
import 'package:speech_to_text_platform_interface/speech_to_text_platform_interface.dart';

void main() {
  test('Voice recomputes item totals from the latest transcript', () {
    for (final text in [
      'mua trà sữa 20k và mua cà phê 30k',
      'mua trà sữa 20k; mua cà phê 30 nghìn',
      'mua trà sữa 20k mua cà phê 30 ngàn đồng'
    ]) {
      expect(ExpenseParser.parse(text).amount, 50000);
      expect(ExpenseParser.parse(text).amount, 50000);
    }
    expect(
        ExpenseParser.parse('mua trà sữa 20k và mua cà phê 50 ngàn đồng')
            .amount,
        70000);
  });
  test('Combines only recognized amounts and keeps a shared category', () {
    final meals =
        ExpenseParser.parse('ăn sáng cùng bạn 45k ăn trưa cùng bạn 35k');
    expect(meals.amount, 80000);
    expect(meals.categoryKey, 'food');
    expect(meals.caption, isNot(contains('45k')));
    expect(meals.caption, isNot(contains('35k')));
    expect(ExpenseParser.parse('ăn sáng cùng bạn 45k ăn trưa cùng bạn').amount,
        45000);
  });

  test('Finds a second price without punctuation or a repeated action', () {
    for (final text in [
      'ăn sáng cùng bạn 45k buổi trưa cùng bạn 35k',
      'bữa sáng 45 nghìn bữa trưa 35 ngàn',
      'bữa sáng 45.000 bữa trưa 35000',
      'bữa sáng bốn mươi lăm nghìn bữa trưa ba mươi lăm nghìn',
    ]) {
      expect(ExpenseParser.parse(text).amount, 80000, reason: text);
    }
    expect(ExpenseParser.parse('mua áo 1 triệu 50k').amount, 1050000);
    expect(ExpenseParser.parse('bữa sáng 45k bữa trưa 35k tổng 80k').amount,
        80000);
  });

  test('Uses Other for a voice entry with different spending categories', () {
    final result = ExpenseParser.parse('ăn sáng 45k đổ xăng 35k');
    expect(result.amount, 80000);
    expect(result.categoryKey, 'other');
    expect(result.hasCategory, isTrue);
  });

  testWidgets('Voice actions have equal touch targets on a narrow screen',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugin.csdcorp.com/speech_to_text'),
      (call) async => false,
    );
    await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthController>(create: (_) => _Auth()),
          ChangeNotifierProvider<ProfileController>(create: (_) => _Profile()),
        ],
        child:
            const MaterialApp(home: Scaffold(body: QuickVoiceExpenseSheet()))));
    await tester.pump();
    final edit =
        tester.getRect(find.widgetWithText(OutlinedButton, 'Sửa chi tiết'));
    final save =
        tester.getRect(find.widgetWithText(ElevatedButton, 'Lưu chi tiêu'));
    expect(edit.size, save.size);
    expect(edit.top, save.top);
    expect(edit.height, greaterThanOrEqualTo(48));
    expect(save.left - edit.right, 8);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
      'Silence, native final and manual stop retain the last words once',
      (tester) async {
    final service = VoiceInputService.instance;
    var stops = 0;
    const channel = MethodChannel('plugin.csdcorp.com/speech_to_text');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      if (call.method == 'locales') return ['vi_VN:Vietnamese'];
      if (call.method == 'stop') stops++;
      return true;
    });
    final words = <String>[];
    final platform = SpeechToTextPlatform.instance;
    Future<void> start() async {
      expect(
          await service.startListening(onResult: (text, _) => words.add(text)),
          isTrue);
      platform.onStatus!('listening');
    }

    void result(String text, {bool finalResult = false}) {
      platform.onTextRecognition!(jsonEncode({
        'alternates': [
          {'recognizedWords': text, 'confidence': 1.0}
        ],
        'resultType': finalResult ? 2 : 0,
      }));
    }

    await start();
    result('ăn');
    await tester.pump(const Duration(milliseconds: 800));
    result('ăn sáng');
    await tester.pump(const Duration(milliseconds: 800));
    expect(stops, 0);
    await tester.pump(const Duration(milliseconds: 400));
    expect(stops, 0);
    await tester.pump(const Duration(milliseconds: 650));
    expect(stops, 1);
    result('ăn sáng', finalResult: true);
    expect(words, ['ăn', 'ăn sáng']);
    platform.onStatus!('done');
    await start();
    result('hai mươi nghìn', finalResult: true);
    await tester.pump();
    expect(stops, 2);
    platform.onStatus!('done');
    await start();
    result('mua cà');
    await service.stopListening();
    result('mua cà phê', finalResult: true);
    await tester.pump();
    expect(words.last, 'mua cà phê');
    expect(stops, 3);
    platform.onStatus!('done');
    await service.cancelListening();
    await tester.pump(const Duration(seconds: 6));
  });
}

class _Profile extends ChangeNotifier implements ProfileController {
  @override
  String get languageCode => 'vi';
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Auth extends ChangeNotifier implements AuthController {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

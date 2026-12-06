import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:meme_app/core/services/place_phone_service.dart';

void main() {
  test('Opens the dialer with a normalized dataset number', () async {
    Uri? target;
    expect(
        await openPlaceDialer('+84 236 3739 888', open: (uri) async {
          target = uri;
          return true;
        }),
        isTrue);
    expect(target?.scheme, 'tel');
    expect(target?.path, '+842363739888');
  });
  test('Supports local phone numbers, brackets, dashes and hotlines', () async {
    for (final value in {
      '(0236) 3739-888': '02363739888',
      '0905.665.058': '0905665058',
      '1900 6017': '19006017',
      '+84 1900 6017': '19006017',
    }.entries) {
      await openPlaceDialer(value.key, open: (uri) async {
        expect(uri.path, value.value);
        return true;
      });
    }
  });
  test('Invalid numbers never attempt a launch', () async {
    for (final phone in [
      '',
      '+',
      '123',
      'N/A',
      '0905+665058',
      '1234567890123456',
      'https://example.com'
    ]) {
      expect(
          await openPlaceDialer(phone, open: (_) async {
            fail('Invalid number must not be launched');
          }),
          isFalse,
          reason: phone);
    }
  });
  test('No installed dialer returns false for visible UI feedback', () async {
    expect(
        await openPlaceDialer('0905665058', open: (_) async => false), isFalse);
  });
  test('Platform errors reach the UI error handler', () async {
    await expectLater(
        openPlaceDialer('0905665058', open: (_) async {
          throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
        }),
        throwsA(isA<PlatformException>()));
  });
}

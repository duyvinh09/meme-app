import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/services/genz_caption_service.dart';

void main() {
  test('Worker prompt uses photo context, category tone and the manual draft',
      () {
    final service = GenZCaptionService.instance;
    final draftPrompt = service.buildCaptionPrompt(
      category: 'Mua sắm',
      language: 'vi',
      draft: '  Mua áo mới  ',
    );
    expect(draftPrompt, contains('chi tiết nhìn thấy trong ảnh'));
    expect(draftPrompt, contains('hóm hỉnh khi săn đồ'));
    expect(draftPrompt, contains('tối đa 15 từ'));
    expect(draftPrompt, contains('"Mua áo mới"'));

    final newPrompt = service.buildCaptionPrompt(
      category: 'Food',
      language: 'en',
      draft: '',
    );
    expect(newPrompt, contains('English Gen Z caption'));
    expect(newPrompt, contains('foodie and playful'));
    expect(newPrompt, contains('at most 15 words'));
    expect(newPrompt, isNot(contains('Rewrite the draft')));
  });

  test('Worker response is trimmed to 15 words', () {
    const fifteen = 'Một hai ba bốn năm sáu bảy tám chín mười '
        'mười một mười hai xong';
    expect(GenZCaptionService.limitCaptionWords('  $fifteen\n thêm '), fifteen);
    expect(
        GenZCaptionService.limitCaptionWords('  Cà  phê nhé! '), 'Cà phê nhé!');
    expect(GenZCaptionService.limitCaptionWords('  '), isEmpty);
  });

  test('Missing image uses the existing rule path without a network call',
      () async {
    final result = await GenZCaptionService.instance.suggest(
      photo: null,
      category: 'Food',
      language: 'en',
      draft: 'Coffee before work',
      recent: const [],
    );
    expect(result, (caption: null, poolUnavailable: true));
  });

  test('food suggestions exhaust each language pool before repeating', () {
    final service = GenZCaptionService.instance;
    final languages = <Set<String>>[];
    for (final language in ['vi', 'en']) {
      var previous = '';
      for (var cycle = 0; cycle < 4; cycle++) {
        final seen = <String>{};
        for (var i = 0; i < 8; i++) {
          final caption = service.getDefaultCaption('Food', language, previous);
          expect(caption, isNot(previous));
          expect(seen.add(caption), isTrue);
          previous = caption;
          final other = service.getDefaultCaption('Transport', language);
          expect(seen, isNot(contains(other)));
        }
        if (cycle == 0) languages.add(seen);
      }
    }
    expect(languages.first.intersection(languages.last), isEmpty);
  });
}

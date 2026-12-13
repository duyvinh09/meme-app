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
    expect(draftPrompt, contains('Tránh nhồi tiếng lóng'));
    expect(draftPrompt, contains('"Mua áo mới"'));

    final newPrompt = service.buildCaptionPrompt(
      category: 'Food',
      language: 'en',
      draft: '',
    );
    expect(newPrompt, contains('English Gen Z caption'));
    expect(newPrompt, contains('foodie and playful'));
    expect(newPrompt, contains('at most 15 words'));
    expect(newPrompt, contains('at most one slang expression'));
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

  test('A draft controls the prompt independently of the app locale', () {
    final service = GenZCaptionService.instance;
    String prompt(String draft, String locale) => service.buildCaptionPrompt(
          category: 'Food',
          language: locale,
          draft: draft,
        );

    for (final draft in ['Ăn trưa với bạn', 'mua ao moi']) {
      expect(prompt(draft, 'en'), prompt(draft, 'vi'));
      expect(prompt(draft, 'en'), contains('chính ngôn ngữ của bản nháp'));
    }
    for (final draft in ['Coffee with Đạt', 'Studio 54 🎧']) {
      expect(prompt(draft, 'vi'), prompt(draft, 'en'));
      expect(
          prompt(draft, 'vi'), contains('in the same language as the draft'));
    }
    expect(prompt('  ', 'vi'), contains('Gen Z tiếng Việt'));
    expect(prompt('  ', 'en'), contains('English Gen Z caption'));
  });

  test('Offline fallback keeps the original draft language and meaning', () {
    final service = GenZCaptionService.instance;
    String fallback(String draft, String locale) => service.fallbackCaption(
          category: 'Food',
          language: locale,
          draft: draft,
          displayed: 'Previous generated caption',
        );

    expect(fallback('Cà phê sáng', 'en'), contains('Làm ly Cà phê sáng'));
    expect(fallback('an trua', 'en'), contains('An trua ngon hết nước chấm'));
    expect(fallback('Coffee with Đạt', 'vi'), contains('some Coffee with Đạt'));
    expect(fallback('Studio 54 🎧', 'vi'), 'Studio 54 🎧');
    expect(fallback('Studio 54 🎧', 'en'), 'Studio 54 🎧');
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

import 'package:flutter_test/flutter_test.dart';
import 'package:meme_app/services/genz_caption_service.dart';

void main() {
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

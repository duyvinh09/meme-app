import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:meme_app/features/capture/services/captured_media_preparation.dart';

void main() {
  test(
      'Square export mirrors only the front camera and preserves the preview source',
      () async {
    final directory = await Directory.systemTemp.createTemp('meme_capture_');
    addTearDown(() => directory.delete(recursive: true));
    final image = img.Image(width: 80, height: 40);
    img.fill(image, color: img.ColorRgb8(255, 0, 0));
    img.fillRect(image,
        x1: 40, y1: 0, x2: 79, y2: 39, color: img.ColorRgb8(0, 0, 255));
    final bytes = img.encodePng(image);
    final source =
        await File('${directory.path}/capture.png').writeAsBytes(bytes);
    for (final front in [false, true]) {
      final output = await prepareCapturedPhoto(source, isFrontCamera: front);
      final square = img.decodeJpg(await output.readAsBytes())!;
      expect((square.width, square.height), (40, 40));
      expect(square.getPixel(5, 20).r > square.getPixel(5, 20).b, !front);
      expect(await source.readAsBytes(), bytes);
    }
  });
}

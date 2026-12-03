import 'dart:io';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:light_compressor_v2/light_compressor_v2.dart';

Future<File> prepareCapturedPhoto(File file, {required bool isFrontCamera}) =>
    Isolate.run(() async {
      final bytes = await file.readAsBytes();
      var original = img.decodeImage(bytes);

      if (original == null) return file;

      // 1. Chuẩn hóa hướng EXIF để kích thước pixel chính xác
      original = img.bakeOrientation(original);

      // 2. Nếu chụp bằng camera trước, lật ngang ảnh để ảnh chụp ra khớp với ảnh gương hiển thị trên màn hình
      if (isFrontCamera) {
        original =
            img.copyFlip(original, direction: img.FlipDirection.horizontal);
      }

      final cropSize =
          original.width < original.height ? original.width : original.height;

      final offsetX = (original.width - cropSize) ~/ 2;
      final offsetY = (original.height - cropSize) ~/ 2;

      final cropped = img.copyCrop(
        original,
        x: offsetX,
        y: offsetY,
        width: cropSize,
        height: cropSize,
      );

      final output = File('${file.path}.square.jpg');
      await output.writeAsBytes(
        img.encodeJpg(cropped, quality: 85),
        flush: true,
      );

      return output;
    });

Future<File> prepareCapturedVideo(File source) async {
  File finalVideoFile = source;

  // Check if video file size > 6MB -> Compress using LightCompressor
  if (await finalVideoFile.exists()) {
    final fileSize = await finalVideoFile.length();
    final sizeMb = fileSize / (1024 * 1024);
    if (sizeMb > 6.0) {
      debugPrint(
          'Video size is ${sizeMb.toStringAsFixed(2)}MB (> 6MB), compressing...');
      try {
        final compressor = LightCompressor();
        final result = await compressor.compressVideo(
          path: finalVideoFile.path,
          videoQuality: VideoQuality.high,
          isMinBitrateCheckEnabled: false,
          video: Video(
              videoName:
                  'meme_vid_${DateTime.now().millisecondsSinceEpoch}.mp4'),
          android: AndroidConfig(isSharedStorage: false),
          ios: IOSConfig(saveInGallery: false),
        );

        if (result is OnSuccess) {
          final compressed = File(result.destinationPath);
          if (await compressed.exists()) {
            finalVideoFile = compressed;
            debugPrint(
                'Video compressed successfully to ${(await compressed.length()) / (1024 * 1024)}MB');
          }
        }
      } catch (compErr) {
        debugPrint('Video compression error: $compErr');
      }
    }
  }

  return finalVideoFile;
}

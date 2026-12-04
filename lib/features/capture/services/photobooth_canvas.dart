import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:image/image.dart' as img;

import '../models/photobooth_frame.dart';

class PhotoboothShot {
  const PhotoboothShot(this.image, {this.mirrored = false});
  final ui.Image image;
  final bool mirrored;
}

class PhotoboothArtwork {
  const PhotoboothArtwork(this.overlay, this.masks);
  final ui.Image overlay;
  final List<ui.Image> masks;

  void dispose() {
    overlay.dispose();
    for (final mask in masks) {
      mask.dispose();
    }
  }
}

/// One scene drives both the small live view and the final full-size export.
@immutable
class PhotoboothScene {
  PhotoboothScene(
      {required this.frame, required List<PhotoboothShot> shots, this.artwork})
      : shots = List.unmodifiable(shots);
  final PhotoboothFrame frame;
  final List<PhotoboothShot> shots;
  final PhotoboothArtwork? artwork;

  @override
  bool operator ==(Object other) =>
      other is PhotoboothScene &&
      other.frame == frame &&
      other.artwork == artwork &&
      listEquals(other.shots, shots);
  @override
  int get hashCode => Object.hash(frame, artwork, Object.hashAll(shots));
}

/// Small contact sheet for classification only. Never draws frame artwork,
/// masks or decorative text, and does not wait for the full JPEG export.
Future<Uint8List> createPhotoboothCategoryImage(PhotoboothScene scene) async {
  if (scene.shots.isEmpty) throw StateError('Photobooth has no photos');
  const size = 224.0;
  final columns = scene.shots.length == 1 ? 1 : 2;
  final rows = (scene.shots.length / columns).ceil();
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()..filterQuality = ui.FilterQuality.low;
  for (var i = 0; i < scene.shots.length; i++) {
    final shot = scene.shots[i];
    final rowStart = (i ~/ columns) * columns;
    final rowColumns = scene.shots.length - rowStart < columns
        ? scene.shots.length - rowStart
        : columns;
    final target = ui.Rect.fromLTWH((i % columns) * size / rowColumns,
        (i ~/ columns) * size / rows, size / rowColumns, size / rows);
    final side = shot.image.width < shot.image.height
        ? shot.image.width.toDouble()
        : shot.image.height.toDouble();
    final source = ui.Rect.fromCenter(
        center: ui.Offset(shot.image.width / 2, shot.image.height / 2),
        width: side,
        height: side);
    canvas.save();
    if (shot.mirrored) {
      canvas.translate(target.left + target.right, 0);
      canvas.scale(-1, 1);
    }
    canvas.drawImageRect(shot.image, source, target, paint);
    canvas.restore();
  }
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(size.toInt(), size.toInt());
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw StateError('Could not prepare category image');
      return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

class PhotoboothCanvasPainter extends CustomPainter {
  PhotoboothCanvasPainter(this.scene);
  final PhotoboothScene scene;
  final _imagePaint = ui.Paint()..filterQuality = ui.FilterQuality.medium;
  final _maskPaint = ui.Paint()
    ..blendMode = ui.BlendMode.dstIn
    ..filterQuality = ui.FilterQuality.medium;
  final _layerPaint = ui.Paint();
  final _backgroundPaint = ui.Paint()..color = const ui.Color(0xFFEBEEF5);
  static const _bounds = ui.Rect.fromLTWH(0, 0, 1080, 1080);

  @override
  void paint(ui.Canvas canvas, ui.Size size) {
    canvas.save();
    canvas.scale(size.width / 1080, size.height / 1080);
    canvas.drawRect(_bounds, _backgroundPaint);
    for (var i = 0; i < scene.shots.length; i++) {
      final shot = scene.shots[i];
      final slot = scene.frame.slots[i];
      final mask = scene.artwork?.masks;
      final masked = mask != null && mask.isNotEmpty;
      if (masked) canvas.saveLayer(slot, _layerPaint);
      canvas.save();
      if (shot.mirrored) {
        canvas.translate(slot.left + slot.right, 0);
        canvas.scale(-1, 1);
      }
      canvas.drawImageRect(
          shot.image, _coverCrop(shot.image, slot), slot, _imagePaint);
      canvas.restore();
      if (masked) {
        canvas.drawImageRect(
            mask[i], _imageBounds(mask[i]), _bounds, _maskPaint);
        canvas.restore();
      }
    }
    final overlay = scene.artwork?.overlay;
    if (overlay != null) {
      canvas.drawImageRect(
          overlay, _imageBounds(overlay), _bounds, _imagePaint);
    }
    canvas.restore();
  }

  // Match the square camera viewport first, then cover the selected frame slot.
  ui.Rect _coverCrop(ui.Image image, ui.Rect slot) {
    final side = image.width < image.height ? image.width : image.height;
    final ratio = slot.width / slot.height;
    final width = ratio < 1 ? side * ratio : side.toDouble();
    final height = ratio > 1 ? side / ratio : side.toDouble();
    return ui.Rect.fromCenter(
        center: ui.Offset(image.width / 2, image.height / 2),
        width: width,
        height: height);
  }

  ui.Rect _imageBounds(ui.Image image) =>
      ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());

  @override
  bool shouldRepaint(covariant PhotoboothCanvasPainter oldDelegate) =>
      oldDelegate.scene != scene;
}

Future<ui.Image> decodePhotoboothImage(Uint8List bytes) async {
  if (bytes.length < 12) throw const FormatException('Truncated image data');
  try {
    final codec = await ui.instantiateImageCodec(bytes,
        targetWidth: 1080, allowUpscaling: false);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  } on Exception catch (error) {
    throw FormatException('Could not decode photobooth image: $error');
  }
}

Future<Uint8List> exportPhotobooth(PhotoboothScene scene) async {
  final recorder = ui.PictureRecorder();
  PhotoboothCanvasPainter(scene)
      .paint(ui.Canvas(recorder), const ui.Size(1080, 1080));
  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(1080, 1080);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Could not encode photobooth image');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}

/// Keep the immediate canvas preview independent of upload-file encoding.
Future<Uint8List> exportPhotoboothJpeg(PhotoboothScene scene) async {
  final png = await exportPhotobooth(scene);
  return compute(_encodePhotoboothJpeg, png);
}

Uint8List _encodePhotoboothJpeg(Uint8List png) {
  const maxBytes = 400000;
  final image = img.decodePng(png);
  if (image == null) throw StateError('Could not decode photobooth export');
  // JPEG has no alpha: flatten transparent parts onto white explicitly.
  final flattened = img.Image(width: image.width, height: image.height);
  img.fill(flattened, color: img.ColorRgb8(255, 255, 255));
  img.compositeImage(flattened, image);
  for (final quality in [90, 82, 74]) {
    final bytes = img.encodeJpg(flattened, quality: quality);
    if (bytes.length <= maxBytes) return bytes;
  }

  for (final side in [864, 720, 540, 360]) {
    final resized = img.copyResize(
      flattened,
      width: side,
      height: side,
      interpolation: img.Interpolation.average,
    );
    final bytes = img.encodeJpg(resized, quality: 80);
    if (bytes.length <= maxBytes) return bytes;
  }
  throw StateError('Photobooth JPEG exceeds the 400 KB export limit');
}

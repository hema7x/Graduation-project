
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import 'app_state.dart';

const _maxSide = 1280;
// Stronger compression makes the AI less sure of what it sees.
const _jpegQuality = 92;

/// Takes or chooses a photo and makes it small. Returns null when the user cancels.
/// Throws an error whose message can be shown to the user.
Future<Uint8List?> pickPhoto(ImageSource source) async {
  final XFile? file;
  try {
    file = await ImagePicker().pickImage(source: source, maxWidth: 1280, maxHeight: 1280, imageQuality: _jpegQuality);
  } catch (_) {
    throw PhotoError(t('The app could not open the camera or the photos. Check its permissions.',
        'التطبيق مش قادر يفتح الكاميرا أو الصور. راجع الصلاحيات.'));
  }
  if (file == null) return null;
  final photo = await compute(_toJpeg, await file.readAsBytes());
  if (photo == null) {
    throw PhotoError(t('This file cannot be opened. Choose another photo.', 'الملف ده مش بيفتح. اختار صورة تانية.'));
  }
  return photo;
}

/// The server accepts only a real JPEG or PNG, so everything becomes a JPEG.
Uint8List? _toJpeg(Uint8List bytes) {
  final photo = img.decodeImage(bytes);
  if (photo == null) return null;
  final jpeg = bytes.length > 2 && bytes[0] == 0xFF && bytes[1] == 0xD8;
  final small = photo.width <= _maxSide && photo.height <= _maxSide;
  if (jpeg && small) return bytes;

  var result = img.bakeOrientation(photo);
  if (!small) {
    result = result.width >= result.height
        ? img.copyResize(result, width: _maxSide, interpolation: img.Interpolation.average)
        : img.copyResize(result, height: _maxSide, interpolation: img.Interpolation.average);
  }
  // JPEG has no transparency: without this, transparent areas turn black.
  final page = img.Image(width: result.width, height: result.height)..clear(img.ColorRgb8(255, 255, 255));
  return img.encodeJpg(img.compositeImage(page, result), quality: _jpegQuality);
}

class PhotoError implements Exception {
  PhotoError(this.message);

  final String message;

  @override
  String toString() => message;
}

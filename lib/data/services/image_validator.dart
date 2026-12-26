import 'dart:typed_data';
import 'dart:ui' as ui;

/// Validates that image bytes can be decoded as a readable image.
class ImageValidator {
  const ImageValidator();

  Future<bool> isReadableImage(Uint8List bytes) async {
    if (bytes.isEmpty) return false;
    ui.Codec? codec;
    ui.Image? image;
    try {
      codec = await ui.instantiateImageCodec(bytes, targetWidth: 128);
      final ui.FrameInfo frame = await codec.getNextFrame();
      image = frame.image;
      return image.width > 0 && image.height > 0;
    } catch (_) {
      return false;
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }
}

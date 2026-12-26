import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// On-device text recognition contract. Production uses the bundled ML Kit
/// Latin model; tests inject fakes.
abstract interface class OcrEngine {
  /// Returns the raw recognized text for the image at [absolutePath].
  /// Throws when recognition cannot complete.
  Future<String> recognizeText(String absolutePath);

  Future<void> close();
}

class MlKitOcrEngine implements OcrEngine {
  TextRecognizer? _recognizer;

  TextRecognizer get _ensureRecognizer =>
      _recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);

  @override
  Future<String> recognizeText(String absolutePath) async {
    final InputImage image = InputImage.fromFilePath(absolutePath);
    final RecognizedText result = await _ensureRecognizer.processImage(image);
    return result.text;
  }

  @override
  Future<void> close() async {
    final TextRecognizer? recognizer = _recognizer;
    _recognizer = null;
    if (recognizer != null) {
      await recognizer.close();
    }
  }
}

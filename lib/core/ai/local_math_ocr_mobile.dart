import 'dart:io';
import 'dart:typed_data';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// On-device OCR service for Android & iOS using bundled ML Kit text recognition.
///
/// Privacy guarantees:
/// - Images are processed STRICTLY on-device (no upload to MathCity or external AI APIs).
/// - Any temporary file created for recognition is deleted in `finally`.
class LocalMathOcrService {
  LocalMathOcrService._();

  static bool get isSupportedOnThisPlatform =>
      Platform.isAndroid || Platform.isIOS;

  static TextRecognizer? _recognizer;

  static Future<String?> recognizeMathExpression(
    Uint8List imageBytes, {
    String? filePath,
  }) async {
    if (!isSupportedOnThisPlatform) return null;

    File? tempFile;
    try {
      final pathToScan = (filePath != null && filePath.isNotEmpty)
          ? filePath
          : await () async {
              final f = File(
                '${Directory.systemTemp.path}/mc_ocr_${DateTime.now().microsecondsSinceEpoch}.jpg',
              );
              await f.writeAsBytes(imageBytes, flush: true);
              tempFile = f;
              return f.path;
            }();

      _recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);
      final inputImage = InputImage.fromFilePath(pathToScan);
      final recognized = await _recognizer!.processImage(inputImage);
      final rawText = recognized.text.trim();
      if (rawText.isEmpty) return null;
      return normalizeRecognizedMath(rawText);
    } catch (_) {
      return null;
    } finally {
      if (tempFile != null) {
        try {
          if (await tempFile!.exists()) {
            await tempFile!.delete();
          }
        } catch (_) {}
      }
    }
  }

  /// Normalizes common OCR misreads inside mathematical expressions.
  static String normalizeRecognizedMath(String raw) {
    return raw
        .replaceAll('\n', ' ')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('−', '-')
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll(':', '/')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static Future<void> dispose() async {
    try {
      await _recognizer?.close();
    } catch (_) {}
    _recognizer = null;
  }
}

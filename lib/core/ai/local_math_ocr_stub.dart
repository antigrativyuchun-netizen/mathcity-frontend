import 'package:flutter/foundation.dart';
import 'local_math_ocr_result.dart';

export 'local_math_ocr_result.dart';

/// Web/non-Android stub for on-device OCR. Zero bytes ever leave the device.
class LocalMathOcrService {
  LocalMathOcrService._();

  @visibleForTesting
  static Future<LocalMathOcrResult> Function(Uint8List bytes)? testRecognizer;

  static bool get isSupportedOnThisPlatform =>
      !kReleaseMode && testRecognizer != null;

  static Future<LocalMathOcrResult> recognizeDetailed(
    Uint8List imageBytes, {
    String? filePath,
  }) async {
    if (!kReleaseMode && testRecognizer != null) {
      return testRecognizer!(imageBytes);
    }
    return const LocalMathOcrResult.unsupported();
  }

  static Future<String?> recognizeMathExpression(
    Uint8List imageBytes, {
    String? filePath,
  }) async {
    final res = await recognizeDetailed(imageBytes, filePath: filePath);
    return res.readable && res.text.isNotEmpty ? res.text : null;
  }

  static String normalizeRecognizedMath(String raw) {
    return raw
        .replaceAll('\r\n', ' ')
        .replaceAll('\n', ' ')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('−', '-')
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static Future<void> dispose() async {}
}

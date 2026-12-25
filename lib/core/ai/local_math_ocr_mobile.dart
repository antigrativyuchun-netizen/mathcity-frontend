import 'dart:typed_data';

/// OCR is disabled. Play Billing still includes DataTransport independently
/// of ML Kit, so assess SDK traffic against each signed release.
class LocalMathOcrService {
  LocalMathOcrService._();

  static bool get isSupportedOnThisPlatform => false;

  static Future<String?> recognizeMathExpression(
    Uint8List imageBytes, {
    String? filePath,
  }) async {
    return null;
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

  static Future<void> dispose() async {}
}

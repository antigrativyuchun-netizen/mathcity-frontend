import 'dart:typed_data';

/// On-device OCR placeholder kept after removing `google_mlkit_text_recognition`.
///
/// Removing the ML Kit SDK completely eliminates `MlKitInitProvider`,
/// `MlKitComponentDiscoveryService`, and `TransportBackendDiscovery` from the
/// Android app manifest so zero diagnostic/telemetry traffic runs at startup
/// before neutral age verification.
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

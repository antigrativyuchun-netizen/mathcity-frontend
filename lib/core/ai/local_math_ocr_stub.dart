import 'dart:typed_data';

/// Web/desktop stub for on-device OCR. Zero bytes leave the device.
class LocalMathOcrService {
  LocalMathOcrService._();

  static bool get isSupportedOnThisPlatform => false;

  static Future<String?> recognizeMathExpression(
    Uint8List imageBytes, {
    String? filePath,
  }) async {
    return null;
  }

  static Future<void> dispose() async {}
}

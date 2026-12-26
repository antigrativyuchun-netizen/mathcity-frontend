import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'local_math_ocr_result.dart';

export 'local_math_ocr_result.dart';

/// 100% on-device, zero-telemetry, Apache 2.0 Tesseract 5.5.1 math OCR bridge.
///
/// - Zero Google ML Kit, zero DataTransport, zero network calls.
/// - Image bytes are processed solely in device RAM and never uploaded.
/// - Never fabricates text when an image is blurry or unreadable.
class LocalMathOcrService {
  LocalMathOcrService._();

  static const MethodChannel _channel =
      MethodChannel('com.mathcityai.mathcity_ai/local_math_ocr');

  /// Test-only override so unit/widget tests can exercise both readable and
  /// unreadable photo OCR paths deterministically. Ignored in release builds.
  @visibleForTesting
  static Future<LocalMathOcrResult> Function(Uint8List bytes)? testRecognizer;

  static bool get isSupportedOnThisPlatform {
    if (!kReleaseMode && testRecognizer != null) return true;
    return !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  }

  static Future<LocalMathOcrResult> recognizeDetailed(
    Uint8List imageBytes, {
    String? filePath,
  }) async {
    if (imageBytes.isEmpty) {
      return const LocalMathOcrResult.unreadable();
    }
    if (!kReleaseMode && testRecognizer != null) {
      final res = await testRecognizer!(imageBytes);
      if (!res.readable) {
        return LocalMathOcrResult.unreadable(
          confidence: res.confidence,
          platformSupported: res.platformSupported,
        );
      }
      final cleaned = normalizeRecognizedMath(res.text);
      if (cleaned.isEmpty) {
        return LocalMathOcrResult.unreadable(
          confidence: res.confidence,
          platformSupported: res.platformSupported,
        );
      }
      return LocalMathOcrResult(
        text: cleaned,
        confidence: res.confidence,
        readable: true,
        platformSupported: res.platformSupported,
      );
    }

    if (!isSupportedOnThisPlatform) {
      return const LocalMathOcrResult.unsupported();
    }

    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'recognizeBytes',
        <String, dynamic>{'bytes': imageBytes},
      ).timeout(const Duration(seconds: 20));
      if (raw == null) {
        return const LocalMathOcrResult.unreadable();
      }
      final readable = raw['readable'] == true;
      final confidence = (raw['confidence'] as num?)?.toInt() ?? 0;
      final rawText = (raw['text'] ?? '').toString();
      final cleaned = normalizeRecognizedMath(rawText);
      if (!readable || cleaned.isEmpty) {
        return LocalMathOcrResult.unreadable(confidence: confidence);
      }
      return LocalMathOcrResult(
        text: cleaned,
        confidence: confidence,
        readable: true,
        platformSupported: true,
      );
    } catch (_) {
      return const LocalMathOcrResult.unreadable();
    }
  }

  static Future<String?> recognizeMathExpression(
    Uint8List imageBytes, {
    String? filePath,
  }) async {
    final res = await recognizeDetailed(imageBytes, filePath: filePath);
    return res.readable && res.text.isNotEmpty ? res.text : null;
  }

  /// Normalizes common OCR quirks inside mathematical expressions while
  /// preserving real Uzbek words (e.g. "250 ning 20% i", "Kasr nima?").
  static String normalizeRecognizedMath(String raw) {
    var s = raw
        .replaceAll('\r\n', ' ')
        .replaceAll('\n', ' ')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('−', '-')
        .replaceAll('×', '*')
        .replaceAll('·', '*')
        .replaceAll('÷', '/')
        .replaceAll('²', '^2')
        .replaceAll('³', '^3')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (s.isEmpty) return '';

    // Normalize uppercase X used as variable in equations/products: "2X + 6 = 16" -> "2x + 6 = 16"
    s = s.replaceAllMapped(
      RegExp(r'(\d)\s*X\b'),
      (m) => '${m.group(1)}x',
    );
    s = s.replaceAllMapped(
      RegExp(r'\bX(\s*[+\-*/=^])'),
      (m) => 'x${m.group(1)}',
    );
    // Fix "O" misread for zero when adjacent to digits or "=" (e.g. "1O", "= O")
    s = s.replaceAllMapped(
      RegExp(r'(\d)O'),
      (m) => '${m.group(1)}0',
    );
    s = s.replaceAllMapped(
      RegExp(r'O(\d)'),
      (m) => '0${m.group(1)}',
    );
    s = s.replaceAllMapped(
      RegExp(r'=\s*O\b'),
      (_) => '= 0',
    );
    // Fix stray ":" between digits as division: "12 : 4" -> "12 / 4"
    s = s.replaceAllMapped(
      RegExp(r'(\d)\s*:\s*(\d)'),
      (m) => '${m.group(1)} / ${m.group(2)}',
    );
    return s.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static Future<void> dispose() async {
    if (!isSupportedOnThisPlatform || (!kReleaseMode && testRecognizer != null)) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('dispose');
    } catch (_) {}
  }
}

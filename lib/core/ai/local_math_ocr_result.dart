/// Structured result from on-device, zero-telemetry math OCR.
/// Never fabricates text: when [readable] is `false`, [text] is always empty.
class LocalMathOcrResult {
  final String text;
  final int confidence;
  final bool readable;
  final bool platformSupported;

  const LocalMathOcrResult({
    required this.text,
    required this.confidence,
    required this.readable,
    required this.platformSupported,
  });

  const LocalMathOcrResult.unreadable({
    this.confidence = 0,
    this.platformSupported = true,
  })  : text = '',
        readable = false;

  const LocalMathOcrResult.unsupported()
      : text = '',
        confidence = 0,
        readable = false,
        platformSupported = false;
}

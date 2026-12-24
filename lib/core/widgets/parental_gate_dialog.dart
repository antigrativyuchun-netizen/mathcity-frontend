import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Adult-only Parental Gate dialog required before allowing minors or
/// unknown-age users to initiate external purchases or navigate outside
/// child-safe app boundaries (Google Play Families Policy).
///
/// NOTE: Technical friction barrier only — NOT Verifiable Parental Consent
/// (VPC) under COPPA/GDPR-K.
class ParentalGateDialog extends StatefulWidget {
  final String title;
  final String description;

  const ParentalGateDialog({
    super.key,
    this.title = 'Ota-onalar tekshiruvi',
    this.description =
        'Davom etish uchun ota-ona yoki kattalar quyidagi misolni yechishi kerak.',
  });

  /// Shows the gate and returns `true` only when the adult solves the challenge.
  static Future<bool> verify(
    BuildContext context, {
    String title = 'Ota-onalar tekshiruvi',
    String description =
        'Xaridni davom ettirish uchun ota-ona yoki kattalar quyidagi misolni yechishi kerak.',
  }) async {
    final res = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => ParentalGateDialog(
        title: title,
        description: description,
      ),
    );
    return res == true;
  }

  /// Convenience helper: returns true immediately for verified adults (18+),
  /// otherwise prompts the [ParentalGateDialog].
  static Future<bool> verifyIfMinor(
    BuildContext context, {
    required int? age,
    required bool isGuest,
    bool parentalConsentRequired = false,
    String title = 'Ota-onalar tekshiruvi',
    String description =
        'Xaridni davom ettirish uchun ota-ona yoki kattalar quyidagi misolni yechishi kerak.',
  }) async {
    final isAdult = !isGuest &&
        !parentalConsentRequired &&
        age != null &&
        age >= 18;
    if (isAdult) return true;
    return verify(context, title: title, description: description);
  }

  @override
  State<ParentalGateDialog> createState() => _ParentalGateDialogState();
}

class _ParentalGateDialogState extends State<ParentalGateDialog> {
  final _answerController = TextEditingController();
  late int _a;
  late int _b;
  late int _c;
  late int _expected;
  String? _error;

  @override
  void initState() {
    super.initState();
    _generateChallenge();
  }

  void _generateChallenge() {
    final rng = math.Random();
    _a = 12 + rng.nextInt(8); // 12..19
    _b = 3 + rng.nextInt(5); // 3..7
    _c = 5 + rng.nextInt(14); // 5..18
    _expected = (_a * _b) + _c;
    _answerController.clear();
    _error = null;
  }

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = int.tryParse(_answerController.text.trim());
    if (parsed == _expected) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _generateChallenge();
        _error = 'Noto‘g‘ri javob. Yangi misol bilan qayta urinib ko‘ring.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          const Icon(Icons.lock_person_rounded,
              color: Color(0xFF6A4CFF), size: 24),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.title,
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.description,
            style: const TextStyle(
              fontFamily: 'Nunito',
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F0FF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD9CEFF)),
            ),
            child: Text(
              '$_a × $_b + $_c = ?',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: Color(0xFF3B1FA8),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('parental_gate_input'),
            controller: _answerController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textAlign: TextAlign.center,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: 'Javobni kiriting',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              isDense: true,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFFDC2626),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Bekor qilish'),
        ),
        ElevatedButton(
          key: const Key('parental_gate_submit'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF6A4CFF),
            foregroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: _submit,
          child: const Text('Tasdiqlash'),
        ),
      ],
    );
  }
}

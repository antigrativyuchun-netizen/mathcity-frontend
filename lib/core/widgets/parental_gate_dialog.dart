import 'dart:math';
import 'package:flutter/material.dart';

/// Lightweight adult verification dialog (Parental Gate) for Google Play Families Policy.
/// Intended to be shown to child/Kids-mode users before purchases, external links,
/// or parental consent acknowledgments. Note: this is a UI gate, not legal identity verification.
class ParentalGateDialog extends StatefulWidget {
  final String title;
  final String description;

  const ParentalGateDialog({
    super.key,
    this.title = 'Ota-ona tekshiruvi',
    this.description =
        'Davom etish uchun ota-ona yoki qonuniy vasiy quyidagi misolni yechishi kerak.',
  });

  static Future<bool> show(
    BuildContext context, {
    String title = 'Ota-ona tekshiruvi',
    String description =
        'Davom etish uchun ota-ona yoki qonuniy vasiy quyidagi misolni yechishi kerak.',
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => ParentalGateDialog(
        title: title,
        description: description,
      ),
    );
    return result == true;
  }

  @override
  State<ParentalGateDialog> createState() => _ParentalGateDialogState();
}

class _ParentalGateDialogState extends State<ParentalGateDialog> {
  final _controller = TextEditingController();
  late int _a;
  late int _b;
  late bool _isMultiply;
  String? _error;

  @override
  void initState() {
    super.initState();
    _generateChallenge();
  }

  void _generateChallenge() {
    final rng = Random();
    _isMultiply = rng.nextBool();
    if (_isMultiply) {
      _a = 6 + rng.nextInt(6); // 6..11
      _b = 7 + rng.nextInt(5); // 7..11
    } else {
      _a = 23 + rng.nextInt(25); // 23..47
      _b = 14 + rng.nextInt(20); // 14..33
    }
    _controller.clear();
    _error = null;
  }

  int get _expected => _isMultiply ? _a * _b : _a + _b;

  void _verify() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == _expected) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _generateChallenge();
        _error = 'Noto‘g‘ri javob. Yangi misolni yechib ko‘ring.';
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final op = _isMultiply ? '×' : '+';
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          const Icon(Icons.family_restroom_rounded, color: Color(0xFF6A4CFF)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.title,
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontWeight: FontWeight.w800,
                fontSize: 18,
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
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFEDE9FE),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$_a $op $_b = ?',
              key: const Key('parental_gate_expression'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: Color(0xFF4C1D95),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('parental_gate_input'),
            controller: _controller,
            keyboardType: TextInputType.number,
            autofocus: true,
            onSubmitted: (_) => _verify(),
            decoration: InputDecoration(
              hintText: 'Javobni kiriting',
              errorText: _error,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Bekor qilish'),
        ),
        ElevatedButton(
          key: const Key('parental_gate_submit'),
          onPressed: _verify,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF6A4CFF),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('Tasdiqlash'),
        ),
      ],
    );
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/media_disclosure.dart';

class TutorPrivacy {
  bool _disclosed = false;
  bool _asking = false;

  static final _privateText = RegExp(
    r'@|https?://|www\.|(?:\d[\s()-]?){9,}|[a-z]{2}\s?\d{7}\b|\b(?:password|parol|passport|pasport|telefonim|manzilim|ismim|familiyam|my name is|my address|номер телефона|меня зовут)\b',
    caseSensitive: false,
  );

  static bool containsPrivateText(String text) => _privateText.hasMatch(text);

  Future<bool> allowText(BuildContext context, String text) async {
    if (!MediaDisclosure.available || _asking) return false;
    if (containsPrivateText(text)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Shaxsiy ma’lumotlarni olib tashlab, faqat matematik savolni yozing.'),
      ));
      return false;
    }
    if (!_disclosed) {
      _asking = true;
      try {
        _disclosed = await MediaDisclosure.confirm(context, MediaUse.tutorText);
      } finally {
        _asking = false;
      }
    }
    return _disclosed && MediaDisclosure.available && context.mounted;
  }

  static Future<bool> report(BuildContext context, String? messageId,
      String? conversationId, String reason) async {
    if (!MediaDisclosure.available || messageId == null ||
        messageId.isEmpty || conversationId == null || conversationId.isEmpty) {
      return false;
    }
    var accepted = false;
    try {
      final res = await ApiClient().dio.post('/ai/report', data: {
        'logId': messageId, 'conversationId': conversationId, 'reason': reason,
      });
      final receipt = res.data?['data']?['reportId'];
      accepted = res.statusCode == 201 && res.data?['success'] == true &&
          receipt is String && receipt.isNotEmpty;
    } catch (_) {
      // A failed delivery remains retryable.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(accepted
            ? 'Shikoyat qabul qilindi va ko‘rib chiqishga yuborildi.'
            : 'Shikoyat yuborilmadi. Iltimos, qayta urinib ko‘ring.'),
      ));
    }
    return accepted;
  }
}

/// Android provides a dedicated on-device recognizer from API 31. Do not
/// fall back to system dictation, browser speech APIs or a cloud provider.
class LocalTutorSpeech {
  static const _channel = MethodChannel('com.mathcityai.mathcity_ai/local_speech');
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android &&
      MediaDisclosure.available;

  static Future<bool> canListen() async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>('available') == true;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> listen() async {
    if (!supported) return null;
    try {
      return await _channel.invokeMethod<String>('listen')
          .timeout(const Duration(seconds: 45));
    } catch (_) {
      await cancel();
      return null;
    }
  }

  static Future<bool> speak(String text) async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>('speak', text)
          .timeout(const Duration(seconds: 90)) == true;
    } catch (_) {
      await stopSpeaking();
      return false;
    }
  }

  static Future<void> _end(String method) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>(method);
    } catch (_) {}
  }

  static Future<void> stopSpeaking() => _end('stopSpeaking');
  static Future<void> finish() => _end('finish');
  static Future<void> cancel() => _end('cancel');
}

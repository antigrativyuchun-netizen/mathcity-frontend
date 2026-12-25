import 'package:flutter/foundation.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../config/app_config.dart';
import 'neutral_age_check_dialog.dart';

enum MediaUse { tutorPhoto, tutorVoice, tutorText, readAnswer, supportPhoto, supportVoice, avatar }

/// Never open the system picker, recorder, voice service or permission sheet
/// before an eligible person has chosen the specific use on this screen.
class MediaDisclosure {
  MediaDisclosure._();

  static bool get available =>
      AccountAccess.signedIn && !AccountAccess.profilePending;

  static bool trustedRemote(String? value) {
    if (!available || value == null) return false;
    final uri = Uri.tryParse(value);
    final project = Uri.tryParse(AppConfig.baseUrl);
    return uri != null && project != null && uri.scheme == 'https' &&
        uri.userInfo.isEmpty && uri.host == project.host && uri.port == project.port;
  }

  /// Re-encode pixels so the original file name, EXIF and GPS metadata
  /// are never part of a profile or support upload.
  static Future<Uint8List> imagePixels(Uint8List source) async {
    if (source.length > 12 * 1024 * 1024) throw const FormatException();
    final codec = await ui.instantiateImageCodec(source,
        targetWidth: 1024, allowUpscaling: false);
    try {
      final frame = await codec.getNextFrame();
      try {
        final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null || data.lengthInBytes > 5 * 1024 * 1024) {
          throw const FormatException();
        }
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  static Future<bool> confirm(BuildContext context, MediaUse use) async {
    if (!available || !context.mounted) return false;
    final prompt = switch (use) {
      MediaUse.tutorText || MediaUse.tutorPhoto || MediaUse.tutorVoice ||
          MediaUse.readAnswer when !kDebugMode => null,
      MediaUse.tutorText => (
        'AI Ustoz bilan suhbat',
        'Yuborgan matningiz MathCity serverida ishlanadi. Savol va javob hisobingiz tarixida saqlanadi. Suhbatni tarixdan o‘chira olasiz. Ism, telefon, manzil yoki parol yozmang.',
        'Roziman, yuborish'),
      MediaUse.tutorPhoto => (
        'Rasmga qarab misol yozish',
        'Tanlangan rasm shu ekranda misolni ko‘chirib yozish uchun ko‘rinadi. MathCity rasmni serverga yubormaydi va avtomatik o‘qimaydi. Faqat yozib, tasdiqlagan matningiz suhbatga yuboriladi.',
        'Rasmni tanlash'),
      MediaUse.tutorVoice => (
        'Ovozni matnga aylantirish',
        'Mikrofon yordamida aytgan misolingiz qurilmadagi nutq xizmati orqali matnga aylanadi. MathCity ovozni saqlamaydi yoki yubormaydi. Matnni tekshirib, o‘zingiz yuborasiz.',
        'Mikrofondan foydalanish'),
      MediaUse.readAnswer => (
        'Javobni tinglash',
        'Javob qurilmaning mahalliy ovoz xizmati orqali o‘qiladi. Mos oflayn ovoz bo‘lmasa, matnni ekranda o‘qishingiz mumkin.',
        'Tinglash'),
      MediaUse.supportPhoto => (
        'Yordam uchun rasm',
        'Yuborish tugmasini bossangiz, rasm MathCity serverida hisobingizga bog‘lab saqlanadi va yordam jamoasi ko‘radi. Hujjat yoki shaxsiy ma’lumot tushgan rasmni tanlamang. Hisobni o‘chirish rasmni ham o‘chiradi.',
        'Roziman, tanlash'),
      MediaUse.supportVoice => (
        'Yordam uchun ovozli xabar',
        'Mikrofon ovozingizni yozadi. Tasdiqlab yuborsangiz, yozuv MathCity serverida hisobingizga bog‘lab saqlanadi va yordam jamoasi eshitadi. Hisobni o‘chirish yozuvni ham o‘chiradi.',
        'Roziman, yozish'),
      MediaUse.avatar => (
        'Profil rasmi',
        'Tanlagan rasmingiz MathCity serverida profilga saqlanadi va boshqa foydalanuvchilarga ko‘rinishi mumkin. Shaxsiy surat o‘rniga belgi tanlashingiz mumkin. Rasmni profilingizdan olib tashlashingiz mumkin.',
        'Roziman, tanlash'),
    };
    if (prompt == null) return false;
    final (title, description, choice) = prompt;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(description),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Bekor qilish')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true),
              child: Text(choice)),
        ],
      ),
    );
    return context.mounted && available && accepted == true;
  }
}

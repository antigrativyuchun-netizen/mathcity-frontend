import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mathcity_ai/features/support/support_screen.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('SupportMessageItem.fromJson supports text/message and imageUrl/attachmentUrl', () {
    final msg = SupportMessageItem.fromJson({
      'id': 'm1',
      'senderType': 'ADMIN',
      'text': 'Sizga admin tomonidan Max (30 kun) sovg‘a qilindi',
      'type': 'system',
      'imageUrl': '/uploads/test.png',
      'status': 'READ',
      'createdAt': '2026-12-01T12:00:00.000Z',
    });

    expect(msg.id, 'm1');
    expect(msg.isAdmin, isTrue);
    expect(msg.type, 'system');
    expect(msg.text, contains('Max'));
    expect(msg.attachmentUrl, '/uploads/test.png');
    expect(msg.status, 'READ');
  });

  testWidgets('SupportScreen renders on narrow mobile (320x640) with zero overflow',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: SupportScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('MathCity Support'), findsOneWidget);
    expect(find.text('Savolim bor'), findsOneWidget);
    expect(find.text('Muammo yuz berdi'), findsOneWidget);
    expect(find.text('Rahmat!'), findsOneWidget);
    expect(find.text('Savolingiz yoki xabaringizni yozing...'), findsOneWidget);
    expect(find.byIcon(Icons.add_photo_alternate_outlined), findsOneWidget);
    expect(find.byIcon(Icons.emoji_emotions_outlined), findsOneWidget);
    expect(find.byIcon(Icons.mic_rounded), findsOneWidget);
    expect(find.byIcon(Icons.send_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('SupportMessageItem.fromJson parses voice, waveform, reply quote and DELIVERED status', () {
    final voiceItem = SupportMessageItem.fromJson({
      'id': 'msg_voice_1',
      'senderRole': 'ADMIN',
      'senderName': 'MathCity Support',
      'text': 'Ovozli javob',
      'type': 'voice',
      'url': '/api/media/files/sample.webm',
      'duration': 14,
      'waveform': [20, 80, 50, 100],
      'replyToId': 'msg_user_1',
      'replyToText': '5 ga 6 ni qosh',
      'replyToSender': 'Ali',
      'deliveredAt': '2026-12-03T12:00:00.000Z',
      'createdAt': '2026-12-03T12:00:00.000Z',
    });

    expect(voiceItem.id, 'msg_voice_1');
    expect(voiceItem.isAdmin, isTrue);
    expect(voiceItem.isVoice, isTrue);
    expect(voiceItem.type, 'voice');
    expect(voiceItem.attachmentUrl, '/api/media/files/sample.webm');
    expect(voiceItem.hasAttachment, isTrue);
    expect(voiceItem.durationSec, 14);
    expect(voiceItem.waveform, hasLength(4));
    expect(voiceItem.waveform.every((v) => v >= 0.0 && v <= 1.0), isTrue);
    expect(voiceItem.replyToId, 'msg_user_1');
    expect(voiceItem.replyToText, '5 ga 6 ni qosh');
    expect(voiceItem.replyToSender, 'Ali');
    expect(voiceItem.status, 'DELIVERED');
  });
}


import 'dart:io';
import 'dart:typed_data';

Future<String> createTempVoicePath() async {
  return '${Directory.systemTemp.path}/mc_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
}

Future<Uint8List?> readRecordedVoiceBytes(String path) async {
  if (path.isEmpty) return null;
  final file = File(path);
  if (!await file.exists()) return null;
  final bytes = await file.readAsBytes();
  try {
    await file.delete();
  } catch (_) {}
  return bytes;
}

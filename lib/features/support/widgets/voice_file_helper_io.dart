import 'dart:io';
import 'dart:typed_data';

Future<String> createTempVoicePath() async {
  return '${Directory.systemTemp.path}/mc_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
}

Future<Uint8List?> readRecordedVoiceBytes(String path) async {
  if (path.isEmpty) return null;
  try {
    return await File(path).readAsBytes();
  } on FileSystemException {
    return null;
  } finally {
    await discardRecordedVoice(path);
  }
}

Future<void> discardRecordedVoice(String path) async {
  if (path.isEmpty) return;
  try {
    await File(path).delete();
  } on FileSystemException {
    // The recorder may have already removed the file during cancellation.
  }
}

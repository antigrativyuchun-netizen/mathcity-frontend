import 'dart:js_interop';
import 'dart:typed_data';
import 'package:dio/dio.dart';

@JS('URL.revokeObjectURL')
external void _revokeObjectURL(JSString url);

Future<String> createTempVoicePath() async => '';

Future<void> discardRecordedVoice(String path) async {
  if (path.startsWith('blob:')) _revokeObjectURL(path.toJS);
}

Future<Uint8List?> readRecordedVoiceBytes(String blobUrlOrPath) async {
  if (!blobUrlOrPath.startsWith('blob:')) return null;
  try {
    final res = await Dio().get<List<int>>(
      blobUrlOrPath,
      options: Options(responseType: ResponseType.bytes),
    );
    if (res.data != null && res.data!.isNotEmpty) {
      return Uint8List.fromList(res.data!);
    }
  } catch (_) {
    return null;
  } finally {
    await discardRecordedVoice(blobUrlOrPath);
  }
  return null;
}

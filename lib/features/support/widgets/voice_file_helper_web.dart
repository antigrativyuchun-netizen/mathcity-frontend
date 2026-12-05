import 'dart:typed_data';
import 'package:dio/dio.dart';

Future<String> createTempVoicePath() async => '';

Future<Uint8List?> readRecordedVoiceBytes(String blobUrlOrPath) async {
  if (blobUrlOrPath.isEmpty) return null;
  try {
    final res = await Dio().get<List<int>>(
      blobUrlOrPath,
      options: Options(responseType: ResponseType.bytes),
    );
    if (res.data != null && res.data!.isNotEmpty) {
      return Uint8List.fromList(res.data!);
    }
  } catch (_) {}
  return null;
}

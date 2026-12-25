import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mathcity_ai/features/support/widgets/voice_file_helper_io.dart';

class _UnreadableRecording extends Fake implements File {
  _UnreadableRecording(this.file);
  final File file;

  @override
  Future<Uint8List> readAsBytes() async => throw const FileSystemException();

  @override
  Future<FileSystemEntity> delete({bool recursive = false}) =>
      file.delete(recursive: recursive);
}

void main() {
  late Directory temp;
  late File recording;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('mathcity_support_test_');
    recording = File('${temp.path}/voice.m4a');
    await recording.writeAsBytes([10, 20, 30]);
  });

  tearDown(() => temp.delete(recursive: true));

  test('a voice draft keeps its bytes and removes its temporary file', () async {
    final bytes = await readRecordedVoiceBytes(recording.path);
    expect(bytes, [10, 20, 30]);
    expect(await recording.exists(), isFalse);
  });

  test('discarding a recording is safe after native cancellation', () async {
    await discardRecordedVoice(recording.path);
    expect(await recording.exists(), isFalse);
    await discardRecordedVoice(recording.path);
    expect(await readRecordedVoiceBytes(recording.path), isNull);
  });

  test('a failed read still removes the temporary recording', () async {
    final bytes = await IOOverrides.runZoned(
      () => readRecordedVoiceBytes(recording.path),
      createFile: (_) => _UnreadableRecording(recording),
    );
    expect(bytes, isNull);
    expect(await recording.exists(), isFalse);
  });
}

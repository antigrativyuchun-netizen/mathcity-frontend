import 'dart:async';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'raster_comparator.dart';

/// Exercise the native storage path without using a developer's OS keychain.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  FlutterSecureStorage.setMockInitialValues({});
  final original = goldenFileComparator;
  if (original is LocalFileComparator &&
      Platform.isMacOS &&
      RegExp(r'\b26[.]').hasMatch(Platform.operatingSystemVersion)) {
    goldenFileComparator = MacRasterComparator(
        original.basedir.resolve('flutter_test_config.dart'));
    // testMain registers tests. Restore only once they have actually run.
    tearDownAll(() => goldenFileComparator = original);
  }
  await testMain();
}

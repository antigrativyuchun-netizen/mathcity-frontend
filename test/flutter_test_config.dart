import 'dart:async';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Exercise the native storage path without using a developer's OS keychain.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  FlutterSecureStorage.setMockInitialValues({});
  await testMain();
}

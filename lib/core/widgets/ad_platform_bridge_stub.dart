import 'package:flutter/foundation.dart';

final Map<String, String> _inMemorySessionStorage = <String, String>{};

String? readSessionStorage(String key) => _inMemorySessionStorage[key];

void writeSessionStorage(String key, String value) {
  _inMemorySessionStorage[key] = value;
}

void clearInMemorySessionStorage() {
  _inMemorySessionStorage.clear();
}

bool isWebTabVisible() => true;

VoidCallback? subscribeWebVisibilityChange(void Function(bool visible) onChange) {
  return null;
}

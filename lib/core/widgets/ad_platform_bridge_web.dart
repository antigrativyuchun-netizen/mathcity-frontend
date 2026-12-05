// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'package:flutter/foundation.dart';

String? readSessionStorage(String key) {
  try {
    return html.window.sessionStorage[key];
  } catch (_) {
    return null;
  }
}

void writeSessionStorage(String key, String value) {
  try {
    html.window.sessionStorage[key] = value;
  } catch (_) {}
}

void clearInMemorySessionStorage() {
  try {
    final keys = html.window.sessionStorage.keys
        .where((k) => k.startsWith('mc_ad_'))
        .toList();
    for (final k in keys) {
      html.window.sessionStorage.remove(k);
    }
  } catch (_) {}
}

bool isWebTabVisible() {
  try {
    return html.document.visibilityState != 'hidden';
  } catch (_) {
    return true;
  }
}

VoidCallback? subscribeWebVisibilityChange(void Function(bool visible) onChange) {
  try {
    final sub = html.document.onVisibilityChange.listen((_) {
      onChange(isWebTabVisible());
    });
    return () => sub.cancel();
  } catch (_) {
    return null;
  }
}

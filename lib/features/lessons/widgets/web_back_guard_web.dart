// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;
import 'package:flutter/foundation.dart';

class WebBackGuard {
  bool _isLocked = false;
  VoidCallback? _onBackAttempt;
  StreamSubscription<html.PopStateEvent>? _sub;

  void setLocked(bool locked, VoidCallback onBackAttempt) {
    _onBackAttempt = onBackAttempt;
    if (locked == _isLocked) return;
    _isLocked = locked;

    if (locked) {
      try {
        html.window.history.pushState(
          {'mathcityTestLock': true},
          '',
          html.window.location.href,
        );
      } catch (_) {}

      _sub ??= html.window.onPopState.listen((_) {
        if (!_isLocked) return;
        try {
          html.window.history.pushState(
            {'mathcityTestLock': true},
            '',
            html.window.location.href,
          );
        } catch (_) {}
        _onBackAttempt?.call();
      });
    } else {
      _sub?.cancel();
      _sub = null;
    }
  }

  void dispose() {
    _isLocked = false;
    _sub?.cancel();
    _sub = null;
    _onBackAttempt = null;
  }
}

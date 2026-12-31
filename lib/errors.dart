import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'api.dart';

final _sent = <String>{};

/// Sends each distinct crash once, at most five per run. Signed-in people only.
void reportErrors() {
  final before = FlutterError.onError;
  FlutterError.onError = (details) {
    before?.call(details);
    _send(details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('$error\n$stack');
    _send(error, stack);
    return true;
  };
}

String clip(String text, int max) => text.length > max ? text.substring(0, max) : text;

void _send(Object error, StackTrace? stack) {
  final message = clip('$error', 300);
  if (!online || message.isEmpty || _sent.length >= 5 || !_sent.add(message)) return;
  // A failed report is dropped: reporting it would loop.
  api('errors', {'message': message, 'stack': clip('${stack ?? ''}', 2000), 'platform': defaultTargetPlatform.name})
      .then((_) {}, onError: (Object _) {});
}

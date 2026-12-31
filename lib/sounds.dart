import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Off by default.
final soundProvider = StateProvider((_) => false);

AudioPlayer? _player;

Future<void> play(WidgetRef ref, String name) async {
  if (!ref.read(soundProvider)) return;
  try {
    final p = _player ??= AudioPlayer();
    await p.stop();
    await p.play(AssetSource('sounds/$name.wav'));
  } catch (e) {
    debugPrint('$e'); // A missing sound must never break an action.
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/stickers.dart';

void main() {
  test('stickers are found in English and Arabic', () {
    expect(stickerMatches('frog_cry', 'cry'), isTrue);
    expect(stickerMatches('frog_cry', 'عياط'), isTrue);
    expect(stickerMatches('bloop_happy', 'شاي'), isFalse);
  });
}

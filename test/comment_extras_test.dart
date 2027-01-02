import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/comment_extras.dart';

void main() {
  test('ages are short in both languages', () {
    final now = DateTime(2027, 1, 2, 12);
    expect(shortAge(now, now, arabic: false), 'now');
    expect(shortAge(now.subtract(const Duration(minutes: 5)), now, arabic: false), '5m');
    expect(shortAge(now.subtract(const Duration(days: 2)), now, arabic: true), '2ي');
  });

  test('shouting is noticed, ordinary text is not', () {
    expect(soundsHeated('ليه كده؟؟؟'), isTrue);
    expect(soundsHeated('WHY WOULD YOU DO THAT'), isTrue);
    expect(soundsHeated('Nice one!'), isFalse);
    expect(soundsHeated('OK'), isFalse);
  });
}

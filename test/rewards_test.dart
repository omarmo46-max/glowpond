import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/rewards.dart';

void main() {
  test('a reward stays open after the streak breaks', () {
    final days = {'2026-12-30', '2026-12-31', '2027-01-01', '2027-01-05'};
    expect(bestStreak(days), 3);
    expect(unlocked('bloop_cool', days), true);
    expect(unlocked('bloop_dance', days), false);
    expect(unlocked('bloop_happy', {}), true);
  });
}

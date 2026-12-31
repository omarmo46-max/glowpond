import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/extras_pages.dart';

void main() {
  test('badges unlock at their thresholds', () {
    expect(earnedBadges(streakDays: 2, joined: 2, followed: 4, opened: 49), isEmpty);
    expect(earnedBadges(streakDays: 3, joined: 3, followed: 5, opened: 50), {'streak3', 'explorer', 'social', 'reader'});
  });
}

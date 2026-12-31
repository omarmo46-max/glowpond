import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/models.dart';
import 'package:glowpond/words.dart';

void main() {
  test('streak counts back from today and stops at a gap', () {
    final now = DateTime(2027, 1, 2);
    expect(streak({'2027-01-02', '2027-01-01', '2026-12-31', '2026-12-29'}, now), 3);
    expect(streak({'2027-01-01'}, now), 0);
  });

  test('feed sort is remembered in the flags', () {
    final s = Store();
    expect(s.feedSort, 0);
    s.feedSort = 2;
    s.feedSort = 3;
    expect(s.feedSort, 3);
    expect(s.flags.length, 1);
  });
}

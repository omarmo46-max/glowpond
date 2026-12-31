import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/circle.dart';

void main() {
  test('weeks start on Monday and countdowns count whole days', () {
    expect(weekKey(DateTime(2027, 1, 3)), '2026-12-28');
    expect(weekKey(DateTime(2027, 1, 4)), '2027-01-04');
    expect(daysLeft(DateTime(2027, 1, 2), DateTime(2026, 12, 31, 23)), 2);
  });
}

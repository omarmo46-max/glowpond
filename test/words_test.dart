import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/words.dart';

void main() {
  test('streak counts back from today and stops at a gap', () {
    final now = DateTime(2027, 1, 2);
    expect(streak({'2027-01-02', '2027-01-01', '2026-12-31', '2026-12-29'}, now), 3);
    expect(streak({'2027-01-01'}, now), 0);
  });
}

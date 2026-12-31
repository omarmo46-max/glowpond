import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/pond_hub.dart';

void main() {
  test('countdown text', () {
    final now = DateTime(2026, 1, 1);
    expect(timeLeft(DateTime(2026, 1, 3, 5), now), '2d 5h');
    expect(timeLeft(DateTime(2026, 1, 1, 3, 20), now), '3h 20m');
    expect(timeLeft(DateTime(2025), now), '');
  });
}

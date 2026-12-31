import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/app_lock.dart';

void main() {
  test('wrong codes slow down after four tries', () {
    expect(lockDelay(4), 0);
    expect(lockDelay(5), 30);
    expect(lockDelay(7), 90);
    expect(lockDelay(100), 300);
  });
}

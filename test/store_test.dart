import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/models.dart';

void main() {
  test('blocked authors are hidden', () {
    final s = Store();
    s.change(() => s.blocked.add('mossy'));
    expect(s.visible.any((p) => p.author == 'mossy'), isFalse);
  });
}

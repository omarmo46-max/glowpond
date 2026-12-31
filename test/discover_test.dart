import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/discover.dart';
import 'package:glowpond/models.dart';

void main() {
  test('best of keeps only the period and sorts by score', () {
    final now = DateTime(2027, 1, 10);
    final posts = [
      Post('a', 'x', 'old', score: 99, age: 24 * 40),
      Post('a', 'x', 'low', score: 2, age: 1),
      Post('a', 'x', 'high', score: 9, age: 2),
    ];
    expect([for (final p in bestOf(posts, 7, now)) p.text], ['high', 'low']);
    expect(isQuestion('ليه؟'), true);
  });
}

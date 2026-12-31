import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/models.dart';
import 'package:glowpond/smart.dart';

void main() {
  test('post types are spread out', () {
    expect(spreadTypes<String>(['a1', 'a2', 'b1'], (s) => s[0]), ['a1', 'b1', 'a2']);
  });

  test('moderator notices come first', () {
    final groups = groupNotices([{'kind': 'reply', 'actor': 'a'}, {'kind': 'mod', 'actor': 'b'}]);
    expect([for (final g in groups) g.$1], ['mod', 'reply']);
  });

  test('a much reported post ranks lower', () {
    final calm = Post('p', 'a', 'x', score: 10), flagged = Post('p', 'a', 'y', score: 10)..flagged = true;
    expect(flagged.hot, lessThan(calm.hot));
  });
}

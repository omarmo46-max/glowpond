import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/api.dart';
import 'package:glowpond/models.dart';

Post post(String id, int day) => Post('gaming', 'a', id)
  ..id = id
  ..at = DateTime(2026, 1, day);

void main() {
  test('a refresh keeps older pages and loaded comments', () {
    final seen = post('b', 2)..comments.add(Comment('x', 'hi'));
    final out = mergeRefresh([seen, post('a', 1)], [post('c', 3), post('b', 2)], morePages: true);
    expect([for (final p in out) p.id], ['c', 'b', 'a']);
    expect(out[1].comments, hasLength(1));
  });

  test('a short feed drops posts that are gone', () {
    final out = mergeRefresh([post('a', 1)], [post('c', 3)], morePages: false);
    expect([for (final p in out) p.id], ['c']);
  });
}

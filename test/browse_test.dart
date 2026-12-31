import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/browse.dart';
import 'package:glowpond/models.dart';

void main() {
  test('top posts keeps the period and sorts by score', () {
    final low = Post('cats', 'a', 'low', score: 1, age: 2);
    final high = Post('cats', 'b', 'high', score: 9, age: 3);
    final old = Post('cats', 'c', 'old', score: 99, age: 100);
    expect(topPosts([low, high, old], 24), [high, low]);
  });

  test('hashtags are counted once per post and ignore links', () {
    final a = Post('cats', 'a', '#Cats #cats x.com/#top');
    final b = Post('cats', 'b', 'قطط #cats #قطط');
    expect(trendingTags([a, b]).map((e) => '${e.key}:${e.value}'), ['cats:2', 'قطط:1']);
  });

  test('comment search finds a match inside replies', () {
    final root = Comment('a', 'hello')..replies.add(Comment('mossy', 'Frogs rule'));
    expect(commentMatches(root, 'frogs'), isTrue);
    expect(commentMatches(root, 'mossy'), isTrue);
    expect(commentMatches(root, 'cats'), isFalse);
  });
}

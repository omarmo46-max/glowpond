import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/smart.dart';

void main() {
  test('notices are grouped by kind', () {
    final g = groupNotices([
      {'kind': 'reply', 'actor': 'a'},
      {'kind': 'award', 'actor': 'b'},
      {'kind': 'reply', 'actor': 'c'},
    ]);
    expect(g.length, 2);
    expect(g.first.$2, ['a', 'c']);
    expect(actorsLine(['a', 'b', 'a', 'c']), 'a، b +1');
  });

  test('spelling suggestion', () {
    expect(didYouMean('gamign', ['gaming', 'food']), 'gaming');
    expect(didYouMean('gaming', ['gaming']), isNull);
    expect(didYouMean('zzzzz', ['food']), isNull);
  });

  test('fresh posts are mixed in and none are lost', () {
    expect(giveNewAChance([1, 2, 3, 4, 5, 100], (n) => n >= 100), [1, 2, 3, 4, 100, 5]);
  });
}

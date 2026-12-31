import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/tools.dart';

void main() {
  test('tags work in Arabic and count once per post', () {
    final tags = trendingTags(['#فوز #فوز', 'go #فوز #win', 'no tags']);
    expect(tags.first.key, 'فوز');
    expect(tags.first.value, 2);
    expect(tags.length, 2);
  });
}

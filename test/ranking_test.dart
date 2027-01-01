import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/ranking.dart';

void main() {
  test('labels follow their thresholds and expire', () {
    expect(badgeFor(age: 2, score: 1, awards: 0), PostBadge.fresh);
    expect(badgeFor(age: 6, score: 1, awards: 0), isNull);
    expect(badgeFor(age: 5, score: 12, awards: 0), PostBadge.rising);
    expect(badgeFor(age: 10, score: 40, awards: 0), PostBadge.trending);
    expect(badgeFor(age: 100, score: 150, awards: 0), PostBadge.top);
    expect(badgeFor(age: 200, score: 150, awards: 0), isNull);
    expect(badgeFor(age: 2, score: 150, awards: 0, hidden: true), PostBadge.fresh);
  });

  test('followed people rank above joined ponds, which rank above the rest', () {
    double at(bool person, bool pond) => feedScore(weight: 5, age: 3, person: person, pond: pond);
    expect(at(true, false), greaterThan(at(false, true)));
    expect(at(false, true), greaterThan(at(false, false)));
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/avatar.dart';

void main() {
  test('a name always gets the same default picture, within range', () {
    expect(defaultAvatarFor('Omar'), defaultAvatarFor('omar'));
    for (final name in ['a', 'bloop', 'x' * 20]) {
      expect(defaultAvatarFor(name), inInclusiveRange(0, defaultAvatars - 1));
    }
  });
}

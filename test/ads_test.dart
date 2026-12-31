import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/ads.dart';

void main() {
  test('an ad stops after its limit and keeps to its place', () {
    final ads = [
      {'id': 'a', 'placement': 'feed', 'perRun': 1},
      {'id': 'b', 'placement': 'post', 'perRun': 2},
    ];
    expect(pickAd(ads, 'feed', {})?['id'], 'a');
    expect(pickAd(ads, 'feed', {'a': 1}), isNull);
    expect(pickAd(ads, 'post', {'b': 1})?['id'], 'b');
  });
}

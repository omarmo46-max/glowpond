import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/models.dart';
import 'package:glowpond/more.dart';

void main() {
  test('spreading ponds avoids repeats and keeps every post', () {
    final list = [for (final p in ['cats', 'cats', 'food', 'tech']) Post(p, 'a', p)];
    expect(spreadPonds(list).map((p) => p.pond), ['cats', 'food', 'cats', 'tech']);
  });
}

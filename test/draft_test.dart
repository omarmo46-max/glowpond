import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/draft.dart';
import 'package:glowpond/models.dart';

void main() {
  test('a draft keeps everything', () {
    final d = Draft(id: 1, pond: 'food', text: 'hello', spans: [Span(0, 5, Fx.neon)], poll: 'a\nb', images: ['x']);
    final back = Draft.fromJson(d.toJson());
    expect(back.toJson(), d.toJson());
    expect(back.spans.single.fx, Fx.neon);
  });
}

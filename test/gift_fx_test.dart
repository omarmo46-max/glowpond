import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/gift_fx.dart';

const gifts = [
  'rose', 'tulip', 'daisy', 'sunflower', 'blossom', 'hibiscus', 'bouquet', 'bear_brown', //
  'bear_pink', 'bear_blue', 'bear_violet', 'bear_gold', 'chocolate', 'balloon', 'giftbox', 'perfume',
  'star', 'lotus', 'cake', 'ring', 'necklace', 'crown', 'diamond', 'swan',
];

void main() {
  testWidgets('every gift scene paints to the end and leaves the screen', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(CupertinoApp(home: Builder(builder: (c) {
      context = c;
      return const SizedBox.expand();
    })));
    for (final gift in gifts) {
      // From the middle, and from a counter in the corner.
      for (final at in [null, const Offset(24, 500)]) {
        giftBurst(context, gift, at: at);
        for (var frame = 0; frame < 28; frame++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: gift);
        expect(find.byType(TweenAnimationBuilder<double>), findsNothing, reason: gift);
      }
    }
  });
}

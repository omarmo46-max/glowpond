import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/gift_fx.dart';
import 'package:glowpond/gift_on.dart';

void main() {
  testWidgets('swells only when the count goes up and keeps the child', (tester) async {
    var builds = 0;
    final child = StatefulBuilder(builder: (_, __) {
      builds++;
      return const SizedBox(width: 100, height: 100);
    });
    Future<void> show(int? value) => tester.pumpWidget(
        Directionality(textDirection: TextDirection.ltr, child: Center(child: Swell(value: value, child: child))));
    await show(null);
    await show(2);
    expect(tester.hasRunningAnimations, isFalse);
    await show(3);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(builds, 1);
  });

  test('gift totals', () {
    expect(giftTotal(null, 'p'), isNull);
    expect(giftTotal({}, 'p'), 0);
    expect(giftTotal({'p': {'rose': 2, 'tulip': 1}}, 'p'), 3);
  });
}

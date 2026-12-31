import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/main.dart';

void main() {
  testWidgets('splash leads to home', (t) async {
    await t.pumpWidget(const ProviderScope(child: GlowpondApp()));
    await t.pump(const Duration(milliseconds: 1500));
    await t.pump();
    await t.tap(find.text('Browse as guest'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('p/gaming'), findsOneWidget);
  });
}

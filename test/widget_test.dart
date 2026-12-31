import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/main.dart';

void main() {
  testWidgets('splash leads to the required sign-in', (t) async {
    await t.pumpWidget(const ProviderScope(child: GlowpondApp()));
    await t.pump(const Duration(milliseconds: 1500));
    await t.pump();
    expect(find.text('Sign up with email'), findsOneWidget);
    expect(find.text('p/gaming'), findsNothing);
  });
}

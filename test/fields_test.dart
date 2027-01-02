import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/fields.dart';

void main() {
  testWidgets('the password can be shown and hidden again', (tester) async {
    await tester.pumpWidget(const CupertinoApp(home: Center(child: PasswordField(placeholder: 'Password'))));
    bool hidden() => tester.widget<CupertinoTextField>(find.byType(CupertinoTextField)).obscureText;
    expect(hidden(), isTrue);
    await tester.tap(find.byIcon(CupertinoIcons.eye));
    await tester.pump();
    expect(hidden(), isFalse);
    await tester.tap(find.byIcon(CupertinoIcons.eye_slash));
    await tester.pump();
    expect(hidden(), isTrue);
  });
}

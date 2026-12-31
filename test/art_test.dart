import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glowpond/bloop.dart';
import 'package:glowpond/loading.dart';
import 'package:glowpond/scenes.dart';

void main() {
  testWidgets('art', (t) async {
    t.view.physicalSize = const Size(1200, 1620);
    t.view.devicePixelRatio = 2;
    Widget cell(Widget w) => SizedBox(width: 200, height: 190, child: Center(child: w));
    await t.pumpWidget(CupertinoApp(
      debugShowCheckedModeBanner: false,
      home: ColoredBox(color: const Color(0xFF0D1026), child: Column(children: [
        Wrap(children: [for (final m in Mood.values) cell(Bloop(mood: m))]),
        Wrap(children: [for (final s in Scene.values) cell(BloopScene(s))]),
        const SizedBox(width: 600, height: 240, child: LilyLoader()),
      ])),
    ));
    await t.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(CupertinoApp), matchesGoldenFile('goldens/art.png'));
    await t.pumpWidget(const CupertinoApp(debugShowCheckedModeBanner: false, home: Splash()));
    await t.pump(const Duration(milliseconds: 1100));
    await expectLater(find.byType(CupertinoApp), matchesGoldenFile('goldens/splash.png'));
  });
}

import 'dart:async';
import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'bloop.dart';
import 'loading.dart';
import 'theme.dart';

/// The usual loader; after 3 seconds it offers something to play while waiting.
class SlowLoader extends StatefulWidget {
  const SlowLoader({super.key});
  @override
  State<SlowLoader> createState() => _SlowLoaderState();
}

class _SlowLoaderState extends State<SlowLoader> {
  Timer? timer;
  var slow = false;

  @override
  void initState() {
    super.initState();
    timer = Timer(const Duration(seconds: 3), () => setState(() => slow = true));
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => slow ? const FireflyHop() : const LilyLoader();
}

/// Tap the pad with the firefly and Bloop jumps to it. Nothing moves on its own.
class FireflyHop extends StatefulWidget {
  const FireflyHop({super.key});
  @override
  State<FireflyHop> createState() => _FireflyHopState();
}

class _FireflyHopState extends State<FireflyHop> {
  var frog = 0, fly = 2, score = 0;

  void jump(int pad) => setState(() {
        frog = pad;
        if (pad != fly) return;
        score++;
        fly = (pad + 1 + Random().nextInt(3)) % 4;
      });

  @override
  Widget build(BuildContext context) => Column(children: [
        Text('${t(context, 'Catch the fireflies', 'اجمع اليراعات')}: $score'),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          for (var i = 0; i < 4; i++)
            CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => jump(i),
                child: Column(children: [
                  SizedBox(height: 24, child: i == fly
                      ? Icon(CupertinoIcons.sparkles, color: yellow, semanticLabel: t(context, 'Firefly', 'يراعة'))
                      : null),
                  SizedBox(height: 50, child: i == frog ? const Bloop(size: 50) : null),
                  Container(width: 56, height: 14,
                      decoration: BoxDecoration(color: teal, borderRadius: BorderRadius.circular(20))),
                ])),
        ]),
      ]);
}

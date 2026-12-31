import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'bloop.dart';
import 'theme.dart';

/// Repeats 0..1; freezes when motion is off.
class Loop extends StatefulWidget {
  const Loop({super.key, required this.builder});
  final Widget Function(double v) builder;
  @override
  State<Loop> createState() => _LoopState();
}

class _LoopState extends State<Loop> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    still(context) ? a.stop() : a.repeat();
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedBuilder(animation: a, builder: (_, __) => widget.builder(a.value));
}

class LilyLoader extends StatelessWidget {
  const LilyLoader({super.key});
  @override
  Widget build(BuildContext context) => Column(children: [
        SizedBox(
          width: 210, height: 110,
          child: Loop(builder: (v) {
            final hop = (v * 2) % 1;
            return Stack(textDirection: TextDirection.ltr, children: [
              for (final x in [5.0, 85.0, 165.0])
                // Each pad dips as Bloop lands on it.
                Positioned(left: x - 4, bottom: -10 - ((v * 2).floor() * 80 + 5 == x && hop < .2 ? 4 : 0),
                    child: Image.asset('assets/art/lily.webp', width: 52)),
              Positioned(left: (v * 2).floor() * 80 + hop * 80, bottom: 8 + sin(hop * pi) * 40,
                  child: const Bloop(size: 50)),
            ]);
          }),
        ),
        for (final w in [1.0, .8, .55])
          FractionallySizedBox(widthFactor: w, child: Container(
              height: 14, margin: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(color: violet.withValues(alpha: .25), borderRadius: BorderRadius.circular(8)))),
      ]);
}

class Splash extends StatelessWidget {
  const Splash({super.key});
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(color: navy,
            image: DecorationImage(image: AssetImage('assets/art/pond.webp'), fit: BoxFit.cover)),
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: still(context) ? 0 : 1200),
            builder: (_, v, __) => CustomPaint(
              painter: _Ripples(v),
              child: SizedBox.square(dimension: 240, child: Center(
                  child: v < .45 ? null : Bloop(mood: v > .8 ? Mood.wink : Mood.happy))),
            ),
          ),
        ),
      );
}

class _Ripples extends CustomPainter {
  _Ripples(this.v);
  final double v;
  @override
  void paint(Canvas c, Size s) {
    final mid = s.center(Offset.zero);
    if (v < .3) {
      c.drawCircle(mid.translate(0, -100 * (1 - v / .3)), 6, Paint()..color = yellow);
      return;
    }
    for (var i = 0; i < 3; i++) {
      final r = ((v - .3) / .7 - i * .2).clamp(0.0, 1.0);
      c.drawCircle(mid, r * 120, Paint()..style = PaintingStyle.stroke..strokeWidth = 2
        ..color = teal.withValues(alpha: 1 - r));
    }
  }

  @override
  bool shouldRepaint(_Ripples old) => old.v != v;
}

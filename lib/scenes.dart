import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'bloop.dart';
import 'loading.dart';
import 'theme.dart';

enum Scene { lost, frozen, pipe }

/// Bloop acting out what went wrong.
class BloopScene extends StatelessWidget {
  const BloopScene(this.scene, {super.key});
  final Scene scene;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 180, height: 140,
        child: Stack(alignment: Alignment.topCenter, children: [
          Bloop(size: 100, mood: switch (scene) {
            Scene.lost => Mood.surprised, Scene.frozen => Mood.sleepy, Scene.pipe => Mood.happy,
          }),
          Positioned.fill(child: Loop(builder: (v) => CustomPaint(painter: _Props(scene, v)))),
        ]),
      );
}

class _Props extends CustomPainter {
  _Props(this.scene, this.v);
  final Scene scene;
  final double v;
  @override
  void paint(Canvas c, Size s) {
    final line = Paint()..style = PaintingStyle.stroke..strokeWidth = 3..strokeCap = StrokeCap.round;
    switch (scene) {
      case Scene.lost: // a folded map with a dashed trail
        const map = Rect.fromLTWH(55, 82, 70, 45);
        c.drawRect(map, Paint()..color = const Color(0xFFFFF1C9));
        for (var i = 0; i < 6; i++) {
          c.drawCircle(Offset(63 + i * 10, 104 + 9 * sin(i + v * 2 * pi)), 2, Paint()..color = violet);
        }
        c.drawRect(map, line..color = yellow);
      case Scene.frozen: // ice sheet and falling snow
        c.drawOval(const Rect.fromLTWH(15, 88, 150, 34), Paint()..color = const Color(0xCCBDF4FF));
        for (var i = 0; i < 9; i++) {
          c.drawCircle(Offset(20.0 + i * 17, ((v + i * .31) % 1) * s.height), 2.5,
              Paint()..color = const Color(0xFF7CCBFF));
        }
      case Scene.pipe: // a leaking pipe and a swinging wrench
        c.drawLine(const Offset(20, 115), const Offset(160, 115), line..color = teal..strokeWidth = 14);
        for (var i = 0; i < 3; i++) {
          final k = (v + i / 3) % 1;
          c.drawCircle(Offset(55 + i * 4, 106 - 30 * sin(k * pi)), 3, Paint()..color = const Color(0xFF4FA8FF));
        }
        const pivot = Offset(138, 80);
        final a = 1.9 + .4 * sin(v * 2 * pi);
        final tip = pivot + Offset(cos(a), sin(a)) * 30;
        c.drawLine(pivot, tip, line..color = yellow..strokeWidth = 6);
        c.drawCircle(tip, 7, line..strokeWidth = 4);
    }
  }

  @override
  bool shouldRepaint(_Props old) => old.v != v;
}

/// Fireflies burst out of the given widget and fade.
void fireflies(BuildContext context) {
  if (still(context)) return;
  final box = context.findRenderObject() as RenderBox;
  final at = box.localToGlobal(box.size.center(Offset.zero));
  late final OverlayEntry entry;
  entry = OverlayEntry(
      builder: (_) => Positioned(
            left: at.dx, top: at.dy,
            child: IgnorePointer(child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1100),
              onEnd: () => entry.remove(),
              builder: (_, v, __) => CustomPaint(painter: _Flies(v)),
            )),
          ));
  Overlay.of(context, rootOverlay: true).insert(entry);
}

class _Flies extends CustomPainter {
  _Flies(this.v);
  final double v;
  @override
  void paint(Canvas c, Size s) {
    final glow = Paint()
      ..color = yellow.withValues(alpha: 1 - v)
      ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 6);
    for (var i = 0; i < 14; i++) {
      final a = i * 2 * pi / 14;
      final r = Curves.easeOut.transform(v) * (50 + i % 4 * 22);
      c.drawCircle(Offset(cos(a) * r + 8 * sin(v * 9 + i), sin(a) * r - 50 * v), 2.5 + i % 3, glow);
    }
  }

  @override
  bool shouldRepaint(_Flies old) => old.v != v;
}

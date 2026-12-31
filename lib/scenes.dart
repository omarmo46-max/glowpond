import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'bloop.dart';
import 'theme.dart';

enum Scene { lost, frozen, pipe }

/// Bloop acting out what went wrong.
class BloopScene extends StatelessWidget {
  const BloopScene(this.scene, {super.key});
  final Scene scene;
  @override
  Widget build(BuildContext context) => BloopArt(scene.name, size: 180);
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

/// The golden lotus pops up with a spring, then fades.
void flyAward(BuildContext context) {
  if (still(context)) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
      builder: (_) => IgnorePointer(child: Center(child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1400),
            onEnd: () => entry.remove(),
            builder: (_, v, __) => Opacity(
                opacity: v < .75 ? 1 : (1 - v) * 4,
                child: Transform.translate(
                    offset: Offset(0, -60 * v),
                    child: Transform.scale(
                        scale: Curves.elasticOut.transform((v * 1.6).clamp(0.0, 1.0)),
                        child: Image.asset('assets/art/award_lotus.webp', width: 170)))),
          ))));
  Overlay.of(context, rootOverlay: true).insert(entry);
}

import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'loading.dart';
import 'theme.dart';

enum Mood { happy, sleepy, surprised, sad, party, wink }

/// Placeholder art drawn in code. Replace with a Rive file later.
class Bloop extends StatelessWidget {
  const Bloop({super.key, this.mood = Mood.happy, this.size = 120});
  final Mood mood;
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
      label: 'Bloop, ${mood.name}',
      // Floats gently and blinks; freezes when motion is off.
      child: Loop(builder: (v) => Transform.translate(
          offset: Offset(0, sin(v * 2 * pi) * size * .025),
          child: CustomPaint(size: Size.square(size), painter: _BloopPainter(mood, v > .93)))));
}

class _BloopPainter extends CustomPainter {
  _BloopPainter(this.mood, this.blink);
  final bool blink;
  final Mood mood;
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 100);
    final gill = switch (mood) {
      Mood.sad => violet, Mood.sleepy => teal, Mood.party => yellow, _ => const Color(0xFFFF2E7E)
    };
    final line = Paint()..color = gill..strokeWidth = 7..strokeCap = StrokeCap.round;
    for (final y in [32.0, 50.0, 68.0]) {
      c.drawLine(Offset(28, 52), Offset(7, y), line);
      c.drawLine(Offset(72, 52), Offset(93, y), line);
    }
    final face = Rect.fromCenter(center: const Offset(50, 55), width: 68, height: 58);
    c.drawOval(face, Paint()..color = pink..maskFilter = const MaskFilter.blur(BlurStyle.solid, 8));
    final ink = Paint()..color = navy..strokeWidth = 3..strokeCap = StrokeCap.round..style = PaintingStyle.stroke;
    final dot = Paint()..color = navy;
    for (final x in [36.0, 64.0]) {
      if (blink || mood == Mood.sleepy || (mood == Mood.wink && x > 50)) {
        c.drawLine(Offset(x - 5, 50), Offset(x + 5, 50), ink);
      } else {
        c.drawCircle(Offset(x, 50), mood == Mood.surprised ? 7 : 5.5, dot);
        c.drawCircle(Offset(x + 2, 48), 2, Paint()..color = CupertinoColors.white);
      }
    }
    if (mood == Mood.surprised) {
      c.drawCircle(const Offset(50, 67), 5, dot);
    } else {
      final sad = mood == Mood.sad;
      c.drawArc(Rect.fromLTWH(42, sad ? 66 : 58, 16, 12), sad ? pi : 0, pi, false, ink);
    }
  }

  @override
  bool shouldRepaint(_BloopPainter old) => old.mood != mood || old.blink != blink;
}

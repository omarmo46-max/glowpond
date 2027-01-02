import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'motion.dart';
import 'theme.dart';

/// A full-screen burst for a gift. The gift decides the style, so each looks different.
void giftBurst(BuildContext context, String gift) {
  if (still(context)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final seed = gift.codeUnits.fold(0, (a, b) => a * 31 + b) & 0xffff;
  late final OverlayEntry entry;
  entry = OverlayEntry(
      builder: (_) => Positioned.fill(
          child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 1600),
                  onEnd: () => entry.remove(),
                  builder: (context, v, __) {
                    final size = MediaQuery.sizeOf(context);
                    final random = Random(seed);
                    // The gift itself flies too, on its own path, so no two gifts look alike.
                    return Stack(children: [
                      Positioned.fill(child: CustomPaint(painter: _Burst(v, seed))),
                      for (var i = 0; i < 8; i++)
                        Positioned(
                            left: size.width * random.nextDouble() + sin(v * pi * (1 + seed % 4) + i) * 40,
                            top: seed.isEven ? size.height * (v * (1 + random.nextDouble()) - .2) : size.height * (1.1 - v * (1 + random.nextDouble())),
                            child: Opacity(
                                opacity: v < .8 ? 1 : (1 - v) * 5,
                                child: Transform.rotate(
                                    angle: v * pi * (seed % 3),
                                    child: Image.asset('assets/art/gifts/$gift.webp', width: 48, errorBuilder: (_, __, ___) => const SizedBox.shrink())))),
                    ]);
                  }))));
  overlay.insert(entry);
}

class _Burst extends CustomPainter {
  _Burst(this.v, this.seed);
  final double v;
  final int seed;

  @override
  void paint(Canvas c, Size s) {
    const colors = [pink, teal, violet, yellow];
    final fade = (v < .7 ? 1.0 : (1 - v) / .3).clamp(0.0, 1.0);
    final mid = s.center(Offset.zero);
    final random = Random(seed);
    final main = colors[seed % 4];
    final style = seed % 3; // lightning, confetti, rings and sparks
    for (var i = 0; i < 36; i++) {
      final angle = random.nextDouble() * 2 * pi, reach = 80 + random.nextDouble() * 220;
      final out = Offset(cos(angle), sin(angle));
      final paint = Paint()..color = colors[(seed + i) % 4].withValues(alpha: fade);
      final at = mid + out * (reach * Curves.easeOut.transform(v));
      if (style == 1) {
        c.drawRect(Rect.fromCenter(center: at + Offset(0, 180 * v * v), width: 10, height: 6), paint);
      } else {
        c.drawCircle(at, 2 + random.nextDouble() * 4, paint);
      }
    }
    if (style == 0) {
      // Bolts flicker twice before fading.
      if ((v * 10).floor().isOdd && v < .6) return;
      final bolt = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = main.withValues(alpha: fade);
      for (var b = 0; b < 4; b++) {
        var x = s.width * (b + .5) / 4, y = 0.0;
        final path = Path()..moveTo(x, y);
        while (y < s.height * min(1, v * 3)) {
          x += random.nextDouble() * 60 - 30;
          y += 50;
          path.lineTo(x, y);
        }
        c.drawPath(path, bolt);
      }
    } else if (style == 2) {
      for (var i = 0; i < 3; i++) {
        final r = ((v * 1.4) - i * .18).clamp(0.0, 1.0);
        c.drawCircle(mid, 260 * r, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = main.withValues(alpha: (1 - r) * fade));
      }
    }
  }

  @override
  bool shouldRepaint(_Burst old) => old.v != v;
}

/// Swells the child once when [value] goes up. It never rebuilds the child from
/// scratch, so a playing video keeps playing, and it stays still on first load.
class Swell extends StatefulWidget {
  const Swell({super.key, required this.value, required this.child});
  final int? value;
  final Widget child;
  @override
  State<Swell> createState() => _SwellState();
}

class _SwellState extends State<Swell> with SingleTickerProviderStateMixin {
  late final run = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));

  @override
  void didUpdateWidget(Swell old) {
    super.didUpdateWidget(old);
    final before = old.value, now = widget.value;
    if (before != null && now != null && now > before && !still(context)) run.forward(from: 0);
  }

  @override
  void dispose() {
    run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: run,
      child: widget.child,
      builder: (_, child) => Transform.scale(scale: 1 + .05 * sin(run.value * pi), child: child));
}

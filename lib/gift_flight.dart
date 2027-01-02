import 'dart:math';
import 'dart:ui' show lerpDouble;
import 'package:flutter/cupertino.dart';
import 'theme.dart';

const _colors = [Color(0xFFFF3366), Color(0xFFFFC400), Color(0xFF00D4FF), Color(0xFF7C4DFF), Color(0xFF00E676), Color(0xFFFF6D00)];

/// Flies a gift from where it was picked to the gift counter under a post or a
/// comment: it shows large first, pulses on the way, and explodes on arrival.
/// [onLand] runs once when it reaches the counter, or at once with reduced motion.
void flyGift(BuildContext context, {required String gift, required Rect from, required Offset to, required VoidCallback onLand}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null || still(context)) {
    onLand();
    return;
  }
  late final OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => _Flight(gift: gift, from: from, to: to, onLand: onLand, onDone: () => entry.remove()));
  overlay.insert(entry);
}

class _Flight extends StatefulWidget {
  const _Flight({required this.gift, required this.from, required this.to, required this.onLand, required this.onDone});
  final String gift;
  final Rect from;
  final Offset to;
  final VoidCallback onLand, onDone;
  @override
  State<_Flight> createState() => _FlightState();
}

class _FlightState extends State<_Flight> with SingleTickerProviderStateMixin {
  // Timeline: 0–.22 rise to centre, .22–.40 hero pose, .40–.72 flight, .72–1 explosion.
  static const _rise = .22, _leave = .40, _land = .72;
  late final run = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  var landed = false;

  @override
  void initState() {
    super.initState();
    Haptics.lightImpact();
    run.addListener(() {
      if (!landed && run.value >= _land) {
        _arrive();
        Haptics.mediumImpact();
      }
    });
    run.forward().whenComplete(widget.onDone);
  }

  void _arrive() {
    if (landed) return;
    landed = true;
    widget.onLand();
  }

  @override
  void dispose() {
    run.dispose();
    super.dispose();
  }

  /// Where the gift is and how big it is at time [v].
  (Offset, double) _at(double v, Offset hero) {
    if (v < _rise) {
      final k = Curves.easeOutBack.transform(v / _rise);
      return (Offset.lerp(widget.from.center, hero, k)!, lerpDouble(widget.from.shortestSide * .7, 150, k)!);
    }
    if (v < _leave) {
      final k = (v - _rise) / (_leave - _rise);
      return (hero, 150 * (1 + .14 * sin(k * pi * 2)));
    }
    final k = Curves.easeInOutCubic.transform(min(1.0, (v - _leave) / (_land - _leave)));
    // A curved path: up and over, then down onto the counter.
    final bend = Offset((hero.dx + widget.to.dx) / 2 + (widget.to.dx < hero.dx ? 110 : -110), min(hero.dy, widget.to.dy) - 90);
    final at = hero * ((1 - k) * (1 - k)) + bend * (2 * (1 - k) * k) + widget.to * (k * k);
    // Grows and shrinks a few times while getting smaller.
    return (at, lerpDouble(150, 26, k)! * (1 + .28 * sin(k * pi * 6) * (1 - k)));
  }

  @override
  Widget build(BuildContext context) {
    final hero = MediaQuery.sizeOf(context).center(const Offset(0, -40));
    return IgnorePointer(
        child: AnimatedBuilder(
            animation: run,
            child: Image.asset('assets/art/gifts/${widget.gift}.webp',
                fit: BoxFit.contain, errorBuilder: (_, __, ___) => const FittedBox(child: Text('🎁'))),
            builder: (_, art) {
              final v = run.value;
              final (at, size) = _at(v, hero);
              return Stack(children: [
                Positioned.fill(
                    child: CustomPaint(
                        painter: _Show(
                  v: v,
                  hero: hero,
                  target: widget.to,
                  // Sparkles follow the places the gift has just been.
                  trail: [if (v > _leave && v < _land) for (var i = 1; i <= 14; i++) _at(max(_leave, v - i * .012), hero).$1],
                ))),
                if (v < _land)
                  Positioned(
                      left: at.dx - size / 2,
                      top: at.dy - size / 2,
                      width: size,
                      height: size,
                      child: Transform.rotate(angle: v > _leave ? sin(v * 30) * .18 : 0, child: art)),
              ]);
            }));
  }
}

class _Show extends CustomPainter {
  _Show({required this.v, required this.hero, required this.target, required this.trail});
  final double v;
  final Offset hero, target;
  final List<Offset> trail;

  Path _star(Offset at, double r, double turn) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final a = turn + i * pi / 5 - pi / 2, d = i.isEven ? r : r * .45;
      final p = at + Offset(cos(a), sin(a)) * d;
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas c, Size s) {
    // Stage lights behind the hero pose: rotating sun rays.
    if (v > .08 && v < .46) {
      final fade = (min((v - .08) / .12, (.46 - v) / .08)).clamp(0.0, 1.0);
      c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF000000).withValues(alpha: .35 * fade));
      for (var i = 0; i < 16; i++) {
        final a = i * pi / 8 + v * 3;
        c.drawPath(
            Path()
              ..moveTo(hero.dx, hero.dy)
              ..lineTo(hero.dx + cos(a - .09) * 240, hero.dy + sin(a - .09) * 240)
              ..lineTo(hero.dx + cos(a + .09) * 240, hero.dy + sin(a + .09) * 240)
              ..close(),
            Paint()..color = (i.isEven ? const Color(0xFFFFC400) : const Color(0xFFFF3366)).withValues(alpha: .45 * fade));
      }
    }
    for (var i = 0; i < trail.length; i++) {
      final k = 1 - i / trail.length;
      final jitter = Offset(sin(i * 2.4 + v * 40), cos(i * 3.1 + v * 40)) * 10;
      c.drawPath(_star(trail[i] + jitter, 9 * k, v * 8), Paint()..color = _colors[i % _colors.length].withValues(alpha: k));
    }
    if (v < .72) return;
    // The explosion at the counter.
    final k = (v - .72) / .28, out = Curves.easeOutCubic.transform(k), fade = (1 - k * k).clamp(0.0, 1.0);
    if (k < .25) {
      c.drawCircle(target, 30 + 240 * k, Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 1 - k * 4));
    }
    for (var ring = 0; ring < 3; ring++) {
      final r = (out * 1.3 - ring * .18).clamp(0.0, 1.0);
      c.drawCircle(
          target,
          130 * r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6 * (1 - r) + 1
            ..color = _colors[ring * 2].withValues(alpha: (1 - r) * fade));
    }
    final random = Random(7);
    for (var i = 0; i < 90; i++) {
      final a = random.nextDouble() * 2 * pi, reach = 40 + random.nextDouble() * 190;
      final at = target + Offset(cos(a), sin(a)) * (reach * out) + Offset(0, 130 * k * k);
      final paint = Paint()..color = _colors[i % _colors.length].withValues(alpha: fade);
      final size = 4 + random.nextDouble() * 6;
      switch (i % 3) {
        case 0:
          c.drawPath(_star(at, size * 1.3, a + k * 6), paint);
        case 1:
          // Tumbling confetti.
          c.save();
          c.translate(at.dx, at.dy);
          c.rotate(a + k * 12);
          c.drawRect(Rect.fromCenter(center: Offset.zero, width: size * 1.8, height: size * .8 * cos(k * 14 + i).abs()), paint);
          c.restore();
        default:
          // Firework streaks pointing away from the centre.
          c.drawLine(at, at - Offset(cos(a), sin(a)) * (size * 3 * (1 - k)), paint..strokeWidth = 3..strokeCap = StrokeCap.round);
      }
    }
  }

  @override
  bool shouldRepaint(_Show old) => old.v != v;
}

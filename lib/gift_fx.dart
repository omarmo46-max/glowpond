import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'theme.dart';

enum _Shape { petal, heart, star, spark, bubble, confetti, bolt, ring, gem, feather, drop, square }

enum _Move { burst, fall, rise, spiral, orbit, fountain, sweep, zigzag, rain, pulse }

/// One effect per gift: what flies, how it moves, its colours and how many.
const _effects = <String, (_Shape, _Move, List<int>, int)>{
  'rose': (_Shape.petal, _Move.fall, [0xFFE11D48, 0xFFFB7185], 34),
  'tulip': (_Shape.petal, _Move.fountain, [0xFFF97316, 0xFFF43F5E], 30),
  'daisy': (_Shape.petal, _Move.spiral, [0xFFFFFFFF, 0xFFFACC15], 40),
  'sunflower': (_Shape.spark, _Move.pulse, [0xFFFACC15, 0xFFF59E0B], 44),
  'blossom': (_Shape.petal, _Move.sweep, [0xFFF9A8D4, 0xFFFCE7F3], 46),
  'hibiscus': (_Shape.petal, _Move.burst, [0xFFDB2777, 0xFFF472B6], 32),
  'bouquet': (_Shape.petal, _Move.rain, [0xFFF43F5E, 0xFFA855F7, 0xFFFACC15], 50),
  'bear_brown': (_Shape.heart, _Move.rise, [0xFFB45309, 0xFFF59E0B], 24),
  'bear_pink': (_Shape.heart, _Move.zigzag, [0xFFEC4899, 0xFFF9A8D4], 28),
  'bear_blue': (_Shape.bubble, _Move.rise, [0xFF38BDF8, 0xFFBAE6FD], 30),
  'bear_violet': (_Shape.heart, _Move.orbit, [0xFF8B5CF6, 0xFFC4B5FD], 26),
  'bear_gold': (_Shape.star, _Move.spiral, [0xFFFBBF24, 0xFFFDE68A], 36),
  'chocolate': (_Shape.square, _Move.rain, [0xFF78350F, 0xFFB45309], 28),
  'balloon': (_Shape.ring, _Move.rise, [0xFFEF4444, 0xFF3B82F6, 0xFF22C55E], 16),
  'giftbox': (_Shape.confetti, _Move.fountain, [0xFFEF4444, 0xFFFACC15, 0xFF22C55E, 0xFF3B82F6], 60),
  'perfume': (_Shape.drop, _Move.sweep, [0xFFC084FC, 0xFF67E8F9], 40),
  'star': (_Shape.star, _Move.burst, [0xFFFDE047, 0xFFFFFFFF], 40),
  'lotus': (_Shape.spark, _Move.orbit, [0xFF34D399, 0xFFF9A8D4], 36),
  'cake': (_Shape.confetti, _Move.burst, [0xFFF472B6, 0xFF60A5FA, 0xFFFDE047], 64),
  'ring': (_Shape.ring, _Move.pulse, [0xFFFBBF24, 0xFFFFFFFF], 12),
  'necklace': (_Shape.bubble, _Move.orbit, [0xFFF8FAFC, 0xFFE9D5FF], 30),
  'crown': (_Shape.bolt, _Move.fall, [0xFFFBBF24, 0xFFFDE68A], 5),
  'diamond': (_Shape.gem, _Move.burst, [0xFF7DD3FC, 0xFFFFFFFF, 0xFFA5B4FC], 30),
  'swan': (_Shape.feather, _Move.zigzag, [0xFFFFFFFF, 0xFFBAE6FD], 26),
};

/// A full-screen effect for a gift. Every gift has its own shape, motion and colours.
/// With [at], it bursts from that point and leaves the gift picture out.
void giftBurst(BuildContext context, String gift, {Offset? at}) {
  if (still(context)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final effect = _effects[gift] ?? _effects['star']!;
  late final OverlayEntry entry;
  entry = OverlayEntry(
      builder: (_) => Positioned.fill(
          child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 1800),
                  onEnd: () => entry.remove(),
                  builder: (_, v, art) => Stack(alignment: Alignment.center, children: [
                        Positioned.fill(child: CustomPaint(painter: _Burst(v, effect, at))),
                        // The gift pops in at the centre, then fades with the effect.
                        if (at == null) Opacity(
                            opacity: v < .75 ? 1 : ((1 - v) * 4).clamp(0.0, 1.0),
                            child: Transform.scale(scale: Curves.elasticOut.transform(min(1.0, v * 1.8)), child: art)),
                      ]),
                  child: Image.asset('assets/art/gifts/$gift.webp', width: 140, errorBuilder: (_, __, ___) => const SizedBox.shrink())))));
  overlay.insert(entry);
}

class _Burst extends CustomPainter {
  _Burst(this.v, this.effect, this.origin);
  final Offset? origin;
  final double v;
  final (_Shape, _Move, List<int>, int) effect;

  @override
  void paint(Canvas c, Size s) {
    final (shape, move, colors, count) = effect;
    final fade = (v < .7 ? 1.0 : (1 - v) / .3).clamp(0.0, 1.0);
    final mid = origin ?? s.center(Offset.zero);
    // The same seed on every frame keeps each particle on its own path.
    final random = Random(count * 31 + shape.index * 7 + move.index);
    final out = Curves.easeOut.transform(v);
    for (var i = 0; i < count; i++) {
      final a = random.nextDouble() * 2 * pi, r = random.nextDouble(), q = random.nextDouble();
      final at = switch (move) {
        _Move.burst => mid + Offset(cos(a), sin(a)) * ((90 + r * 220) * out),
        _Move.fall => Offset(s.width * r + sin(v * 6 + a) * 24, s.height * (v * (.8 + q) - q * .4)),
        _Move.rise => Offset(s.width * r + sin(v * 5 + a) * 18, s.height * (1.1 - v * (.6 + q * .8))),
        _Move.spiral => mid + Offset(cos(a + v * 7), sin(a + v * 7)) * (30 + r * 230 * out),
        _Move.orbit => mid + Offset(cos(a + v * 5) * (110 + r * 60), sin(a + v * 5) * (60 + r * 40)),
        _Move.fountain => Offset(mid.dx + cos(a) * s.width * .45 * v, s.height * .75 - (s.height * (.5 + q * .35)) * v + s.height * .6 * v * v),
        _Move.sweep => Offset(s.width * (v * 1.8 - r), s.height * q + sin(v * 8 + a) * 30),
        _Move.zigzag => Offset(s.width * r + (asin(sin(v * 12 + a)) * 30), s.height * (q * .9 + .25 - v * .35)),
        _Move.rain => Offset(s.width * r, s.height * (v * 1.6 - q * .6)),
        _Move.pulse => mid + Offset(cos(i * 2 * pi / count), sin(i * 2 * pi / count)) * (60 + 200 * ((v * 2 + (i % 3) / 3) % 1)),
      };
      final paint = Paint()..color = Color(colors[i % colors.length]).withValues(alpha: fade);
      _draw(c, shape, at, 6 + q * 8, a + v * 6 * (r - .5), paint, s, random);
    }
  }

  void _draw(Canvas c, _Shape shape, Offset at, double size, double turn, Paint paint, Size s, Random random) {
    if (shape == _Shape.bolt) {
      // Bolts run from the top edge and flicker.
      if ((v * 12).floor().isOdd && v < .6) return;
      var x = random.nextDouble() * s.width, y = 0.0;
      final path = Path()..moveTo(x, y);
      while (y < s.height * min(1.0, v * 3)) {
        x += random.nextDouble() * 60 - 30;
        y += 50;
        path.lineTo(x, y);
      }
      c.drawPath(path, paint..style = PaintingStyle.stroke..strokeWidth = 4);
      return;
    }
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(turn);
    final path = Path();
    switch (shape) {
      case _Shape.petal:
        c.drawOval(Rect.fromCenter(center: Offset.zero, width: size * 2, height: size), paint);
      case _Shape.heart:
        path
          ..moveTo(0, size)
          ..cubicTo(-size * 1.8, -size * .2, -size * .7, -size * 1.4, 0, -size * .4)
          ..cubicTo(size * .7, -size * 1.4, size * 1.8, -size * .2, 0, size);
        c.drawPath(path, paint);
      case _Shape.star || _Shape.spark:
        final points = shape == _Shape.star ? 5 : 4;
        for (var i = 0; i < points * 2; i++) {
          final radius = i.isEven ? size : size * (shape == _Shape.star ? .45 : .2);
          final p = Offset(cos(i * pi / points - pi / 2), sin(i * pi / points - pi / 2)) * radius;
          i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        c.drawPath(path..close(), paint);
      case _Shape.bubble:
        c.drawCircle(Offset.zero, size * .7, paint);
      case _Shape.ring:
        c.drawCircle(Offset.zero, size * 1.3, paint..style = PaintingStyle.stroke..strokeWidth = 3);
      case _Shape.confetti:
        c.drawRect(Rect.fromCenter(center: Offset.zero, width: size * 1.4, height: size * .6), paint);
      case _Shape.square:
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCircle(center: Offset.zero, radius: size * .7), const Radius.circular(3)), paint);
      case _Shape.gem:
        path
          ..moveTo(0, size)
          ..lineTo(-size, -size * .2)
          ..lineTo(-size * .5, -size * .8)
          ..lineTo(size * .5, -size * .8)
          ..lineTo(size, -size * .2)
          ..close();
        c.drawPath(path, paint);
      case _Shape.feather:
        c.drawOval(Rect.fromCenter(center: Offset.zero, width: size * 2.6, height: size * .7), paint);
        c.drawLine(Offset(-size * 1.6, 0), Offset(size * 1.6, 0), paint..strokeWidth = 1.5);
      case _Shape.drop:
        path
          ..moveTo(0, -size)
          ..quadraticBezierTo(size, size * .4, 0, size * .7)
          ..quadraticBezierTo(-size, size * .4, 0, -size);
        c.drawPath(path, paint);
      case _Shape.bolt:
        break;
    }
    c.restore();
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

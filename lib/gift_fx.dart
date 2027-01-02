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

/// Moving lightning: from the sky, spreading out, a web, a crackling cage,
/// streaks across the screen, or a twisting storm.
enum _Bolts { sky, radial, web, cage, across, twister }

/// Explosions: fireworks, a nova with rays, shockwaves, meteors or a vortex.
enum _Blast { fireworks, nova, shock, meteors, vortex }

/// The spectacle of each gift. No two share the same pair.
const _shows = <String, (_Bolts, _Blast, List<int>)>{
  'rose': (_Bolts.radial, _Blast.fireworks, [0xFFFF1744, 0xFFFF80AB, 0xFFFFD180]),
  'tulip': (_Bolts.sky, _Blast.fireworks, [0xFFFF6D00, 0xFFFF1744, 0xFFFFEA00]),
  'daisy': (_Bolts.cage, _Blast.vortex, [0xFFFFFF00, 0xFFFFFFFF, 0xFF00E676]),
  'sunflower': (_Bolts.radial, _Blast.nova, [0xFFFFD600, 0xFFFF9100, 0xFFFFFF8D]),
  'blossom': (_Bolts.across, _Blast.vortex, [0xFFFF80AB, 0xFFEA80FC, 0xFFFFFFFF]),
  'hibiscus': (_Bolts.web, _Blast.fireworks, [0xFFF50057, 0xFFD500F9, 0xFFFFAB40]),
  'bouquet': (_Bolts.twister, _Blast.fireworks, [0xFFFF4081, 0xFF7C4DFF, 0xFF1DE9B6]),
  'bear_brown': (_Bolts.cage, _Blast.shock, [0xFFFF9100, 0xFFFFD180, 0xFFFF3D00]),
  'bear_pink': (_Bolts.cage, _Blast.fireworks, [0xFFFF4081, 0xFFF8BBD0, 0xFF40C4FF]),
  'bear_blue': (_Bolts.web, _Blast.shock, [0xFF00B0FF, 0xFF18FFFF, 0xFF536DFE]),
  'bear_violet': (_Bolts.twister, _Blast.vortex, [0xFF7C4DFF, 0xFFE040FB, 0xFF00E5FF]),
  'bear_gold': (_Bolts.radial, _Blast.vortex, [0xFFFFC400, 0xFFFFF59D, 0xFFFF6D00]),
  'chocolate': (_Bolts.across, _Blast.shock, [0xFFFF8F00, 0xFF8D6E63, 0xFFFFE57F]),
  'balloon': (_Bolts.across, _Blast.fireworks, [0xFFFF1744, 0xFF2979FF, 0xFF00E676]),
  'giftbox': (_Bolts.sky, _Blast.shock, [0xFF00E676, 0xFFFF1744, 0xFFFFEA00]),
  'perfume': (_Bolts.twister, _Blast.nova, [0xFFE040FB, 0xFF18FFFF, 0xFFB388FF]),
  'star': (_Bolts.radial, _Blast.meteors, [0xFFFFEA00, 0xFFFFFFFF, 0xFF448AFF]),
  'lotus': (_Bolts.web, _Blast.vortex, [0xFF1DE9B6, 0xFFFF80AB, 0xFF76FF03]),
  'cake': (_Bolts.sky, _Blast.meteors, [0xFFFF4081, 0xFF40C4FF, 0xFFFFFF00]),
  'ring': (_Bolts.cage, _Blast.nova, [0xFFFFD740, 0xFFFFFFFF, 0xFFFF6E40]),
  'necklace': (_Bolts.web, _Blast.nova, [0xFFE1BEE7, 0xFFFFFFFF, 0xFF82B1FF]),
  'crown': (_Bolts.sky, _Blast.nova, [0xFFFFC400, 0xFFFFFF8D, 0xFFFF1744]),
  'diamond': (_Bolts.radial, _Blast.shock, [0xFF00E5FF, 0xFFFFFFFF, 0xFF651FFF]),
  'swan': (_Bolts.across, _Blast.meteors, [0xFF80D8FF, 0xFFFFFFFF, 0xFFB388FF]),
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
                  duration: const Duration(milliseconds: 2400),
                  onEnd: () => entry.remove(),
                  builder: (_, v, art) => Stack(alignment: Alignment.center, children: [
                        Positioned.fill(child: CustomPaint(painter: _Burst(v, effect, _shows[gift] ?? _shows['star']!, at))),
                        // The gift pops in at the centre, then fades with the effect.
                        if (at == null) Opacity(
                            opacity: v < .75 ? 1 : ((1 - v) * 4).clamp(0.0, 1.0),
                            child: Transform.scale(scale: Curves.elasticOut.transform(min(1.0, v * 1.8)), child: art)),
                      ]),
                  child: Image.asset('assets/art/gifts/$gift.webp', width: 140, errorBuilder: (_, __, ___) => const SizedBox.shrink())))));
  overlay.insert(entry);
}

class _Burst extends CustomPainter {
  _Burst(this.v, this.effect, this.show, this.origin);
  final (_Bolts, _Blast, List<int>) show;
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
    // A dim stage makes the light stand out on a bright theme too.
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF000000).withValues(alpha: .45 * fade * min(1.0, v * 6)));
    _blast(c, s, mid, fade);
    _lightning(c, s, mid, fade);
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

  Color _tone(int i) => Color(show.$3[i % show.$3.length]);

  /// Light that adds up where it overlaps.
  Paint _light(Color color, double alpha) => Paint()
    ..color = color.withValues(alpha: alpha.clamp(0.0, 1.0))
    ..blendMode = BlendMode.plus;

  void _blast(Canvas c, Size s, Offset mid, double fade) {
    final random = Random(show.$1.index * 101 + show.$2.index);
    switch (show.$2) {
      case _Blast.fireworks:
        // Six explosions, one after another, around the screen.
        for (var b = 0; b < 6; b++) {
          final at = b == 0 ? mid : Offset(s.width * (.15 + random.nextDouble() * .7), s.height * (.15 + random.nextDouble() * .55));
          final k = (v - b * .11) / .42;
          if (k <= 0 || k >= 1) continue;
          final reach = 130 * Curves.easeOutCubic.transform(k);
          c.drawCircle(at, 26 * (1 - k), _light(_tone(b), 1 - k)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));
          for (var i = 0; i < 28; i++) {
            final dir = Offset(cos(i * pi / 14), sin(i * pi / 14));
            final end = at + dir * reach * (i.isEven ? 1 : .62) + Offset(0, 70 * k * k);
            c.drawLine(end - dir * (22 * (1 - k)), end, _light(_tone(b + i), 1 - k * k)..strokeWidth = 3..strokeCap = StrokeCap.round);
            c.drawCircle(end, 2.6 * (1 - k) + 1, _light(const Color(0xFFFFFFFF), 1 - k));
          }
        }
      case _Blast.nova:
        c.drawCircle(mid, 60 + 90 * sin(v * pi), _light(_tone(0), .7 * fade)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 45));
        for (var i = 0; i < 20; i++) {
          final a = i * pi / 10 + v * 2.2, reach = s.longestSide * Curves.easeOut.transform(v) * (i.isEven ? .8 : .45);
          c.drawPath(
              Path()
                ..moveTo(mid.dx, mid.dy)
                ..lineTo(mid.dx + cos(a - .05) * reach, mid.dy + sin(a - .05) * reach)
                ..lineTo(mid.dx + cos(a + .05) * reach, mid.dy + sin(a + .05) * reach)
                ..close(),
              _light(_tone(i), .5 * fade));
        }
      case _Blast.shock:
        for (var i = 0; i < 5; i++) {
          final k = (v * 1.7 - i * .17).clamp(0.0, 1.0);
          if (k == 0 || k == 1) continue;
          c.drawCircle(mid, s.longestSide * .6 * Curves.easeOut.transform(k),
              _light(_tone(i), 1 - k)..style = PaintingStyle.stroke..strokeWidth = 30 * (1 - k) + 2..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
        }
      case _Blast.meteors:
        for (var i = 0; i < 16; i++) {
          final k = v * 1.9 - random.nextDouble() * .8;
          final x = s.width * random.nextDouble() * 1.3;
          if (k <= 0 || k >= 1) continue;
          final head = Offset(x - s.width * .35 * k, s.height * .75 * k);
          c.drawLine(head + const Offset(55, -115), head, _light(_tone(i), .8 * fade)..strokeWidth = 5..strokeCap = StrokeCap.round);
          c.drawCircle(head, 9, _light(_tone(i + 1), fade)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
        }
      case _Blast.vortex:
        for (var arm = 0; arm < 5; arm++) {
          for (var i = 0; i < 26; i++) {
            final r = i * 8.0 * min(1.0, v * 2.5), a = arm * 2 * pi / 5 + i * .22 + v * 9;
            c.drawCircle(mid + Offset(cos(a), sin(a)) * r, 7 * (1 - i / 30), _light(_tone(arm + i ~/ 9), fade * (1 - i / 30)));
          }
        }
    }
  }

  /// A jagged line between two points: a colored glow under a white core.
  void _bolt(Canvas c, Offset from, Offset to, Color color, double alpha, Random random) {
    var points = [from, to];
    var jitter = (to - from).distance * .18;
    for (var step = 0; step < 4; step++) {
      points = [
        for (var i = 0; i < points.length - 1; i++) ...[
          points[i],
          (points[i] + points[i + 1]) / 2 + Offset(random.nextDouble() - .5, random.nextDouble() - .5) * jitter,
        ],
        points.last,
      ];
      jitter /= 2;
    }
    final path = Path()..addPolygon(points, false);
    c.drawPath(path, _light(color, alpha)..style = PaintingStyle.stroke..strokeWidth = 11..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
    c.drawPath(path, _light(color, alpha)..style = PaintingStyle.stroke..strokeWidth = 3.5);
    c.drawPath(path, _light(const Color(0xFFFFFFFF), alpha)..style = PaintingStyle.stroke..strokeWidth = 1.4);
  }

  void _lightning(Canvas c, Size s, Offset mid, double fade) {
    if (v > .85) return;
    // A new shape about 14 times a second makes the lightning crawl.
    final random = Random((v * 34).floor() * 97 + show.$1.index);
    final grow = min(1.0, v * 3), turn = v * 4;
    Offset around(double a, double r) => mid + Offset(cos(a), sin(a)) * r;
    switch (show.$1) {
      case _Bolts.sky:
        for (var i = 0; i < 5; i++) {
          final top = Offset(s.width * (i + .5) / 5 + sin(turn + i) * 40, 0);
          _bolt(c, top, Offset.lerp(top, mid, grow)!, _tone(i), fade, random);
        }
      case _Bolts.radial:
        for (var i = 0; i < 9; i++) {
          _bolt(c, mid, around(i * 2 * pi / 9 + turn * .6, (120 + random.nextDouble() * 130) * grow), _tone(i), fade, random);
        }
      case _Bolts.web:
        for (var i = 0; i < 7; i++) {
          final a = around(i * 2 * pi / 7 + turn, 170 * grow);
          _bolt(c, a, around((i + 2) * 2 * pi / 7 + turn, 170 * grow), _tone(i), .85 * fade, random);
          c.drawCircle(a, 7, _light(_tone(i + 1), fade)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
        }
      case _Bolts.cage:
        for (var ring = 0; ring < 2; ring++) {
          final r = (95.0 + ring * 55) * grow, spin = turn * (ring == 0 ? 1 : -1);
          for (var i = 0; i < 8; i++) {
            _bolt(c, around(i * pi / 4 + spin, r), around((i + 1) * pi / 4 + spin, r), _tone(ring + i), fade, random);
          }
        }
      case _Bolts.across:
        for (var i = 0; i < 4; i++) {
          final y = s.height * (.18 + i * .2) + sin(turn * 2 + i) * 30, reach = s.width * grow;
          _bolt(c, Offset(i.isEven ? 0 : s.width, y), Offset(i.isEven ? reach : s.width - reach, y + 40), _tone(i), .9 * fade, random);
        }
      case _Bolts.twister:
        for (var arm = 0; arm < 3; arm++) {
          var last = mid;
          for (var i = 1; i <= 5; i++) {
            final next = around(arm * 2 * pi / 3 + turn * 1.6 + i * .75, i * 44.0 * grow);
            _bolt(c, last, next, _tone(arm), fade, random);
            last = next;
          }
        }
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

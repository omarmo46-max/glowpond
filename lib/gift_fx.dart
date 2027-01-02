import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'theme.dart';

/// One scene per gift, drawn from what the gift is. Colors belong to the scene.
final _scenes = <String, (void Function(_Scene), List<int>)>{
  'rose': ((p) => p.petalHeart(), [0xFFFF1744, 0xFFD50032, 0xFFFF80AB]),
  'tulip': ((p) => p.garden(), [0xFFFF1744, 0xFFFF9100, 0xFFFFEA00, 0xFFE040FB]),
  'daisy': ((p) => p.bloom(), [0xFFFFFFFF, 0xFFFFF9C4, 0xFFFFC400]),
  'sunflower': ((p) => p.sunrise(), [0xFFFFD600, 0xFFFF9100, 0xFFFFFF8D]),
  'blossom': ((p) => p.sakuraWind(), [0xFFFF80AB, 0xFFF8BBD0, 0xFFFFFFFF]),
  'hibiscus': ((p) => p.kaleidoscope(), [0xFFF50057, 0xFFFF6D00, 0xFF00E676, 0xFFD500F9]),
  'bouquet': ((p) => p.flowerWorks(), [0xFFFF4081, 0xFF7C4DFF, 0xFF1DE9B6, 0xFFFFEA00]),
  'bear_brown': ((p) => p.pawWalk(), [0xFFFF9100, 0xFFFFD180, 0xFFFF6E40]),
  'bear_pink': ((p) => p.heartbeat(), [0xFFFF4081, 0xFFFF80AB, 0xFFF50057]),
  'bear_blue': ((p) => p.ocean(), [0xFF00B0FF, 0xFF18FFFF, 0xFF2962FF]),
  'bear_violet': ((p) => p.galaxy(), [0xFF7C4DFF, 0xFFE040FB, 0xFF00E5FF, 0xFFFFFFFF]),
  'bear_gold': ((p) => p.coinRain(), [0xFFFFC400, 0xFFFFD740, 0xFFFF8F00]),
  'chocolate': ((p) => p.chocolateMelt(), [0xFF5D4037, 0xFF8D6E63, 0xFFFFCC80]),
  'balloon': ((p) => p.balloonPop(), [0xFFFF1744, 0xFF2979FF, 0xFF00E676, 0xFFFFEA00, 0xFFD500F9]),
  'giftbox': ((p) => p.streamers(), [0xFFFF1744, 0xFF00E676, 0xFFFFEA00, 0xFF2979FF]),
  'perfume': ((p) => p.mist(), [0xFFE040FB, 0xFF18FFFF, 0xFFFF80AB, 0xFFB388FF]),
  'star': ((p) => p.constellation(), [0xFFFFEA00, 0xFFFFFFFF, 0xFF82B1FF]),
  'lotus': ((p) => p.pondRipples(), [0xFF1DE9B6, 0xFFFF80AB, 0xFF76FF03]),
  'cake': ((p) => p.party(), [0xFFFF4081, 0xFF40C4FF, 0xFFFFFF00, 0xFF69F0AE]),
  'ring': ((p) => p.weddingRings(), [0xFFFFD740, 0xFFFFF8E1, 0xFFFF80AB]),
  'necklace': ((p) => p.pearls(), [0xFFFFFFFF, 0xFFE1BEE7, 0xFFB3E5FC]),
  'crown': ((p) => p.royalThunder(), [0xFFFFC400, 0xFFFFFF8D, 0xFFFF1744]),
  'diamond': ((p) => p.prism(), [0xFFFF1744, 0xFFFFEA00, 0xFF00E676, 0xFF00E5FF, 0xFF651FFF]),
  'swan': ((p) => p.aurora(), [0xFF00E5FF, 0xFF69F0AE, 0xFFB388FF]),
};

/// A full-screen scene for a gift. With [at], it starts from that point and
/// leaves the gift picture out.
void giftBurst(BuildContext context, String gift, {Offset? at}) {
  if (still(context)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final scene = _scenes[gift] ?? _scenes['star']!;
  late final OverlayEntry entry;
  entry = OverlayEntry(
      builder: (_) => Positioned.fill(
          child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 2600),
                  onEnd: () => entry
                    ..remove()
                    ..dispose(),
                  builder: (_, v, art) => Stack(alignment: Alignment.center, children: [
                        Positioned.fill(child: CustomPaint(painter: _Painter(v, scene, at))),
                        if (at == null)
                          Opacity(
                              opacity: v < .75 ? 1 : ((1 - v) * 4).clamp(0.0, 1.0),
                              child: Transform.scale(scale: Curves.elasticOut.transform(min(1.0, v * 1.8)), child: art)),
                      ]),
                  child: Image.asset('assets/art/gifts/$gift.webp', width: 140, errorBuilder: (_, __, ___) => const SizedBox.shrink())))));
  overlay.insert(entry);
}

class _Painter extends CustomPainter {
  _Painter(this.v, this.scene, this.origin);
  final double v;
  final (void Function(_Scene), List<int>) scene;
  final Offset? origin;

  @override
  void paint(Canvas c, Size s) {
    final fade = (v < .75 ? 1.0 : (1 - v) / .25).clamp(0.0, 1.0);
    c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF000000).withValues(alpha: .5 * fade * min(1.0, v * 6)));
    // A counter sits near the edge: move the scene in so its shapes are not cut off.
    final from = origin, mx = min(170.0, s.width / 2), my = min(170.0, s.height / 2);
    final mid = from == null ? s.center(Offset.zero) : Offset(from.dx.clamp(mx, s.width - mx), from.dy.clamp(my, s.height - my));
    scene.$1(_Scene(c, s, v, fade, mid, scene.$2));
  }

  @override
  bool shouldRepaint(_Painter old) => old.v != v;
}

/// One frame of a scene. The random seed is fixed, so each piece keeps its path.
class _Scene {
  _Scene(this.c, this.s, this.v, this.fade, this.mid, this.colors);
  final Canvas c;
  final Size s;
  final double v, fade;
  final Offset mid;
  final List<int> colors;
  final random = Random(11);

  double get r => random.nextDouble();
  double get grow => Curves.easeOutCubic.transform(min(1.0, v * 2));
  Offset dir(double a) => Offset(cos(a), sin(a));

  Paint fill(int i, [double alpha = 1]) => Paint()..color = Color(colors[i % colors.length]).withValues(alpha: (alpha * fade).clamp(0.0, 1.0));
  Paint line(int i, double width, [double alpha = 1]) =>
      fill(i, alpha)..style = PaintingStyle.stroke..strokeWidth = width..strokeCap = StrokeCap.round;
  Paint glow(int i, double blur, [double alpha = 1]) =>
      fill(i, alpha)..blendMode = BlendMode.plus..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);

  void turned(Offset at, double angle, void Function() draw) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(angle);
    draw();
    c.restore();
  }

  void petal(Offset at, double size, double angle, Paint paint) => turned(at, angle, () {
        c.drawPath(
            Path()
              ..moveTo(-size, 0)
              ..quadraticBezierTo(0, -size * .9, size, 0)
              ..quadraticBezierTo(0, size * .9, -size, 0),
            paint);
      });

  /// A point on a heart outline, t from 0 to 2π, about 32 units wide.
  Offset heartPoint(double t) =>
      Offset(16 * pow(sin(t), 3).toDouble(), -(13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)));

  void heart(Offset at, double size, Paint paint) {
    final path = Path();
    for (var i = 0; i <= 24; i++) {
      final p = at + heartPoint(i * pi / 12) * (size / 16);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    c.drawPath(path, paint);
  }

  void sparkle(Offset at, double size, Paint paint) {
    final path = Path()..moveTo(at.dx, at.dy - size);
    for (final p in [Offset(size, 0), Offset(0, size), Offset(-size, 0), Offset(0, -size)]) {
      path.quadraticBezierTo(at.dx, at.dy, at.dx + p.dx, at.dy + p.dy);
    }
    c.drawPath(path, paint);
  }

  void flower(Offset at, double size, int color, double spin) {
    for (var i = 0; i < 6; i++) {
      petal(at + dir(spin + i * pi / 3) * size * .7, size * .7, spin + i * pi / 3, fill(color));
    }
    c.drawCircle(at, size * .35, fill(color + 2));
  }

  /// Rose: petals fly in and build a giant beating heart.
  void petalHeart() {
    final beat = 1 + .08 * sin(v * pi * 8);
    for (var i = 0; i < 90; i++) {
      final from = Offset(r * s.width, r < .5 ? -40 : s.height + 40);
      final to = mid + heartPoint(i * 2 * pi / 90) * 9.0 * beat;
      petal(Offset.lerp(from, to, grow)!, 9 + r * 6, i + v * 5 * (1 - grow), fill(i % 3));
    }
    heart(mid, 140 * beat * grow, glow(0, 40, .35));
  }

  /// Tulip: a garden grows up from the bottom of the screen.
  void garden() {
    for (var i = 0; i < 11; i++) {
      final x = s.width * (i + .5) / 11, h = s.height * (.18 + r * .28) * grow;
      final top = Offset(x + sin(v * 6 + i) * 10, s.height - h);
      c.drawPath(
          Path()
            ..moveTo(x, s.height)
            ..quadraticBezierTo(x - 20, s.height - h * .5, top.dx, top.dy),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..color = const Color(0xFF00C853).withValues(alpha: fade));
      for (final a in [-.5, 0.0, .5]) {
        petal(top + Offset(a * 16, -14), 22 * grow, -pi / 2 + a * .6, fill(i + (a == 0 ? 1 : 0)));
      }
      sparkle(top - Offset(sin(i + v * 9) * 20, 40 + v * 60 * r), 7, fill(i + 2));
    }
  }

  /// Daisy: one huge flower opens, layer after layer.
  void bloom() {
    for (var layer = 0; layer < 3; layer++) {
      final k = Curves.elasticOut.transform((v * 2 - layer * .25).clamp(0.0, 1.0));
      for (var i = 0; i < 16; i++) {
        final a = i * pi / 8 + layer * .2 + v * (layer.isEven ? .8 : -.8);
        petal(mid + dir(a) * (150 - layer * 40) * k, (58 - layer * 12) * k, a, fill(layer.isEven ? 0 : 1, .92));
      }
    }
    c.drawCircle(mid, 34 * grow, fill(2));
    c.drawCircle(mid, 70 * grow, glow(2, 30, .5));
  }

  /// Sunflower: the sun rises and fills the screen with warm rays.
  void sunrise() {
    final sun = Offset.lerp(Offset(mid.dx, s.height + 80), mid, grow)!;
    for (var i = 0; i < 24; i++) {
      final a = i * pi / 12 + v * 1.5, reach = s.longestSide * grow;
      c.drawPath(
          Path()
            ..moveTo(sun.dx, sun.dy)
            ..lineTo(sun.dx + cos(a - .06) * reach, sun.dy + sin(a - .06) * reach)
            ..lineTo(sun.dx + cos(a + .06) * reach, sun.dy + sin(a + .06) * reach)
            ..close(),
          fill(i % 2, .3));
    }
    for (var i = 3; i > 0; i--) {
      c.drawCircle(sun, i * 32 + sin(v * 12) * 5, glow(i, 24, .6));
    }
  }

  /// Blossom: a spring wind carries a storm of sakura across.
  void sakuraWind() {
    for (var i = 0; i < 90; i++) {
      final x = s.width * (v * 2.2 - r * 1.1), y = s.height * r + sin(v * 7 + i) * 45;
      petal(Offset(x, y), 7 + r * 9, v * 14 + i, fill(i % 3, .95));
    }
    for (var i = 0; i < 4; i++) {
      final y = s.height * (.2 + i * .2);
      c.drawPath(
          Path()
            ..moveTo(s.width * (v * 2 - 1), y)
            ..quadraticBezierTo(s.width * (v * 2 - .6), y - 60, s.width * (v * 2 - .2), y),
          line(2, 3, .6));
    }
  }

  /// Hibiscus: a turning tropical kaleidoscope.
  void kaleidoscope() {
    for (var ring = 0; ring < 5; ring++) {
      final radius = (36 + ring * 36) * grow, n = 6 + ring * 4;
      for (var i = 0; i < n; i++) {
        final a = i * 2 * pi / n + v * 3 * (ring.isEven ? 1 : -1);
        petal(mid + dir(a) * radius, 17 + sin(v * 10 + ring) * 5, a + v * 4, fill(ring, .9));
      }
      c.drawCircle(mid, radius + 16, line(ring + 1, 2, .5));
    }
  }

  /// Bouquet: fireworks made of whole flowers.
  void flowerWorks() {
    for (var b = 0; b < 5; b++) {
      final at = b == 0 ? mid : Offset(s.width * (.15 + r * .7), s.height * (.12 + r * .55));
      final k = (v - b * .12) / .5;
      if (k <= 0 || k >= 1) continue;
      for (var i = 0; i < 10; i++) {
        final end = at + dir(i * pi / 5) * 120 * Curves.easeOutCubic.transform(k) + Offset(0, 90 * k * k);
        c.drawLine(at, end, line(b + i, 2, .5 * (1 - k)));
        flower(end, 16 * (1 - k * .6), b + i, v * 6);
      }
    }
  }

  /// Brown bear: paw prints walk up the screen and leave warm hearts.
  void pawWalk() {
    for (var i = 0; i < 9; i++) {
      final k = (v * 11 - i).clamp(0.0, 1.0);
      if (k == 0) continue;
      final at = Offset(mid.dx + (i.isEven ? -55 : 55), s.height * (.9 - i * .09));
      turned(at, i.isEven ? -.25 : .25, () {
        final size = 20 * Curves.elasticOut.transform(k);
        c.drawOval(Rect.fromCenter(center: Offset(0, size * .4), width: size * 2, height: size * 1.6), fill(0));
        for (var t = 0; t < 4; t++) {
          c.drawCircle(Offset((t - 1.5) * size * .65, -size * (t == 1 || t == 2 ? 1 : .6)), size * .32, fill(1));
        }
      });
      heart(at + Offset(i.isEven ? -50 : 50, -40 - v * 60), 13 * k, fill(2));
    }
  }

  /// Pink bear: a big heart beats and sends out little hearts.
  void heartbeat() {
    final beat = 1 + .18 * pow(sin(v * pi * 6).abs(), 6);
    for (var i = 4; i > 0; i--) {
      heart(mid, (45 + i * 32) * beat * grow, i == 4 ? glow(0, 35, .5) : line(i, 5, .9));
    }
    for (var i = 0; i < 40; i++) {
      // Drawn before the check, so every heart keeps the same path in every frame.
      final k = (v * 1.8 - r * .8).clamp(0.0, 1.0), a = r * 2 * pi, reach = 80 + r * 260, size = 6 + r * 12;
      if (k > 0) heart(mid + dir(a) * reach * k, size, fill(i % 3, 1 - k * .7));
    }
  }

  /// Blue bear: the screen fills with the sea, waves and bubbles.
  void ocean() {
    final level = s.height * (1 - .65 * sin(v * pi));
    for (var w = 0; w < 3; w++) {
      final path = Path()..moveTo(0, s.height);
      for (var x = 0.0; x <= s.width + 12; x += 12) {
        path.lineTo(x, level + w * 36 + sin(x / 45 + v * 14 + w * 2) * 20);
      }
      c.drawPath(path..lineTo(s.width, s.height)..close(), fill(w, .45));
    }
    for (var i = 0; i < 40; i++) {
      final at = Offset(r * s.width + sin(v * 8 + i) * 14, s.height * (1.15 - v * (.5 + r)));
      final size = 5 + r * 16;
      c.drawCircle(at, size, line(1, 2));
      c.drawCircle(at - Offset(size * .35, size * .35), size * .2, fill(1));
    }
  }

  /// Violet bear: a spinning galaxy.
  void galaxy() {
    c.drawCircle(mid, 60 * grow, glow(1, 45, .9));
    for (var i = 0; i < 260; i++) {
      final arm = i % 3, d = r * 220 * grow;
      final a = arm * 2 * pi / 3 + d / 42 + v * 5 + (r - .5) * .6;
      final at = mid + Offset(cos(a) * d, sin(a) * d * .65);
      c.drawCircle(at, .8 + r * 2.6, fill(arm + (i % 11 == 0 ? 1 : 0))..blendMode = BlendMode.plus);
    }
    for (var i = 0; i < 30; i++) {
      sparkle(Offset(r * s.width, r * s.height), 7 * sin(v * 12 + i).abs(), fill(3));
    }
  }

  /// Golden bear: gold coins pour down and pile up.
  void coinRain() {
    for (var i = 0; i < 80; i++) {
      final x = r * s.width, rest = s.height - 16 - r * s.height * .16;
      final y = min(rest, -40 + (v * 2.4 - r * .9) * s.height);
      final flip = y < rest ? cos(v * 16 + i).abs() : 1.0;
      final coin = Rect.fromCenter(center: Offset(x, y), width: 26 * flip + 3, height: 26);
      c.drawOval(coin, fill(i % 3));
      c.drawOval(coin.deflate(4), line(2, 2));
    }
    c.drawCircle(mid, 110 * sin(v * pi), glow(1, 60, .45));
  }

  /// Chocolate: melted chocolate drips from the top.
  void chocolateMelt() {
    final path = Path()..moveTo(0, 0);
    const n = 9;
    for (var i = 0; i < n; i++) {
      final w = s.width / n, drop = (60 + r * s.height * .35) * sin(min(1.0, v * 1.4) * pi / 2) * fade;
      path
        ..lineTo(i * w, 46)
        ..cubicTo(i * w + w * .2, 46, i * w + w * .15, 46 + drop, i * w + w * .5, 46 + drop)
        ..cubicTo(i * w + w * .85, 46 + drop, i * w + w * .8, 46, (i + 1) * w, 46);
    }
    c.drawPath(path..lineTo(s.width, 0)..close(), fill(0));
    for (var i = 0; i < 36; i++) {
      final at = mid + dir(r * 2 * pi) * (50 + r * 190) * grow;
      turned(at, v * 5 + i, () {
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCircle(center: Offset.zero, radius: 9), const Radius.circular(3)), fill(i % 2));
        c.drawRect(Rect.fromCircle(center: Offset.zero, radius: 4), line(2, 1.5));
      });
    }
  }

  /// Balloon: balloons float up, then pop into confetti one by one.
  void balloonPop() {
    for (var i = 0; i < 14; i++) {
      final x = s.width * (.08 + r * .84), pop = .35 + r * .45, speed = .6 + r * .5;
      final at = Offset(x + sin(v * 6 + i) * 14, s.height * (1.1 - min(v, pop) * speed * 1.5));
      if (v < pop) {
        c.drawPath(
            Path()
              ..moveTo(at.dx, at.dy + 28)
              ..quadraticBezierTo(at.dx + 14, at.dy + 55, at.dx, at.dy + 85),
            line(3, 1.5, .8));
        c.drawOval(Rect.fromCenter(center: at, width: 44, height: 56), fill(i));
        c.drawOval(Rect.fromCenter(center: at - const Offset(9, 12), width: 9, height: 15),
            Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: .6));
      } else {
        final k = min(1.0, (v - pop) / .3);
        for (var p = 0; p < 14; p++) {
          final end = at + dir(p * pi / 7) * 80 * Curves.easeOut.transform(k) + Offset(0, 70 * k * k);
          turned(end, k * 9 + p, () => c.drawRect(const Rect.fromLTWH(-5, -3, 10, 6), fill(i + p, 1 - k)));
        }
      }
    }
  }

  /// Gift box: party streamers shoot out in curls.
  void streamers() {
    for (var i = 0; i < 22; i++) {
      final a = -pi / 2 + (r - .5) * 3.4, reach = (160 + r * 280) * grow;
      final path = Path()..moveTo(mid.dx, mid.dy);
      for (var t = .04; t <= 1; t += .04) {
        final wob = sin(t * 18 + i + v * 8) * 16 * t;
        final p = mid + dir(a) * reach * t + dir(a + pi / 2) * wob + Offset(0, 230 * t * t * v);
        path.lineTo(p.dx, p.dy);
      }
      c.drawPath(path, line(i, 5));
    }
    for (var i = 0; i < 70; i++) {
      final end = mid + dir(r * 2 * pi) * (40 + r * 240) * grow + Offset(0, 200 * v * v);
      turned(end, v * 12 + i, () => c.drawRect(const Rect.fromLTWH(-5, -3, 10, 6), fill(i)));
    }
  }

  /// Perfume: soft clouds of scented color with glints.
  void mist() {
    for (var i = 0; i < 26; i++) {
      final a = r * 2 * pi + v * (i.isEven ? 1.6 : -1.6), d = (30 + r * 190) * grow;
      c.drawCircle(mid + dir(a) * d - Offset(0, v * 80), 30 + r * 50 * v, glow(i, 30, .35));
    }
    for (var i = 0; i < 45; i++) {
      final at = mid + Offset((r - .5) * s.width * grow, (r - .5) * s.height * .6 - v * 90);
      sparkle(at, 11 * sin(v * 9 + i * 1.7).abs(), fill(i));
    }
  }

  /// Star: stars appear, join into one great star, then shoot away.
  void constellation() {
    final points = [for (var i = 0; i < 10; i++) mid + dir(i * pi / 5 - pi / 2) * (i.isEven ? 160.0 : 68.0)];
    final drawn = (v * 22).clamp(0.0, 10.0);
    for (var i = 0; i < drawn.floor(); i++) {
      c.drawLine(points[i], points[(i + 1) % 10], line(0, 3));
      sparkle(points[i], 16 + 5 * sin(v * 20 + i), fill(1));
      c.drawCircle(points[i], 14, glow(0, 10));
    }
    for (var i = 0; i < 12; i++) {
      final k = v * 2.2 - .7 - r * .5;
      if (k <= 0 || k >= 1) continue;
      final head = mid + dir(i * pi / 6) * 420 * k;
      c.drawLine(mid + dir(i * pi / 6) * 420 * max(0.0, k - .22), head, line(2, 4));
      sparkle(head, 12, fill(1));
    }
  }

  /// Lotus: ripples on a night pond, a lotus opening and fireflies.
  void pondRipples() {
    for (var i = 0; i < 6; i++) {
      final k = (v * 1.8 - i * .16) % 1;
      c.drawOval(Rect.fromCenter(center: mid, width: 460 * k, height: 180 * k), line(0, 3, 1 - k));
    }
    for (var i = -3; i <= 3; i++) {
      final a = -pi / 2 + i * .38 * grow;
      petal(mid + dir(a) * 48 * grow, 58 * grow, a, fill(i.isEven ? 1 : 0, .9));
    }
    for (var i = 0; i < 36; i++) {
      final at = Offset(r * s.width + sin(v * 7 + i) * 24, r * s.height + cos(v * 6 + i) * 24);
      c.drawCircle(at, 6, glow(2, 6, sin(v * 10 + i).abs()));
    }
  }

  /// Cake: candles light up and a party explodes around them.
  void party() {
    for (var i = -2; i <= 2; i++) {
      final base = mid + Offset(i * 34, 90);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(base.dx - 5, base.dy, 10, 46), const Radius.circular(4)), fill(i + 2));
      if (v > (i + 2) * .06) {
        final flame = base - const Offset(0, 14);
        c.drawCircle(flame, 16 + sin(v * 40 + i) * 3, glow(2, 10));
        petal(flame, 12 + sin(v * 33 + i) * 2, -pi / 2, fill(2));
      }
    }
    for (var b = 0; b < 5; b++) {
      final at = Offset(s.width * (.15 + r * .7), s.height * (.12 + r * .3));
      final k = (v - .2 - b * .1) / .4;
      if (k <= 0 || k >= 1) continue;
      for (var i = 0; i < 24; i++) {
        final end = at + dir(i * pi / 12) * 110 * Curves.easeOutCubic.transform(k) + Offset(0, 60 * k * k);
        c.drawCircle(end, 4.5 * (1 - k) + 1, fill(b + i));
      }
    }
  }

  /// Ring: two wedding rings slide together and shine.
  void weddingRings() {
    final gap = 30 + (1 - grow) * s.width * .6;
    for (final side in [-1, 1]) {
      final at = mid + Offset(side * gap, 0);
      c.drawCircle(at, 58, line(0, 18, .35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
      c.drawCircle(at, 58, line(0, 9));
      c.drawCircle(at, 58, line(1, 2));
    }
    final flash = sin(((v - .45) / .3).clamp(0.0, 1.0) * pi);
    sparkle(mid - const Offset(0, 50), 110 * flash, fill(1));
    for (var i = 0; i < 26; i++) {
      heart(Offset(r * s.width, s.height * (1.1 - v * (.5 + r))), 6 + r * 9, fill(2, .85));
    }
  }

  /// Necklace: pearls string themselves into a heart.
  void pearls() {
    const n = 44;
    for (var i = 0; i < min(n, (v * 90).floor()); i++) {
      final at = mid + heartPoint(i * 2 * pi / n) * (9.5 + sin(v * 9) * .3);
      c.drawCircle(at, 15, glow(1, 9, .5));
      c.drawCircle(at, 10, fill(i % 3));
      c.drawCircle(at - const Offset(3, 3), 3, Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: fade));
    }
    for (var i = 0; i < 20; i++) {
      sparkle(Offset(r * s.width, r * s.height), 12 * sin(v * 11 + i).abs(), fill(i, .8));
    }
  }

  /// Crown: royal thunder strikes from the sky. The one scene with lightning.
  void royalThunder() {
    final jitter = Random((v * 28).floor());
    for (var i = 0; i < 5 && v < .8; i++) {
      var at = Offset(s.width * (i + .5) / 5, 0);
      final path = Path()..moveTo(at.dx, 0);
      for (var step = 1; step <= 9; step++) {
        final straight = Offset.lerp(Offset(s.width * (i + .5) / 5, 0), mid, step / 9 * min(1.0, v * 4))!;
        at = straight + Offset((jitter.nextDouble() - .5) * 46, 0);
        path.lineTo(at.dx, at.dy);
      }
      c.drawPath(path, line(i % 2, 12)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
      c.drawPath(path, line(1, 2.5));
    }
    c.drawCircle(mid, 90 * grow + sin(v * 25) * 8, glow(0, 40, .8));
    for (var i = 0; i < 40; i++) {
      sparkle(mid + dir(r * 2 * pi) * (60 + r * 220) * grow + Offset(0, 120 * v * v), 5 + r * 10, fill(i % 3));
    }
  }

  /// Diamond: light splits into rainbow laser beams.
  void prism() {
    for (var i = 0; i < 15; i++) {
      final a = i * 2 * pi / 15 + v * 2.4;
      c.drawLine(mid, mid + dir(a) * s.longestSide * grow, line(i, 4 + 5 * sin(v * 14 + i).abs(), .75)..blendMode = BlendMode.plus);
    }
    turned(mid, v * 2, () {
      for (var ring = 1; ring <= 3; ring++) {
        final d = ring * 46.0 * grow;
        c.drawPath(Path()..addPolygon([Offset(0, -d), Offset(d, 0), Offset(0, d), Offset(-d, 0)], true), line(ring + 2, 3));
      }
    });
    for (var i = 0; i < 40; i++) {
      sparkle(Offset(r * s.width, r * s.height), 14 * pow(sin(v * 10 + i * 2.3).abs(), 3).toDouble(), fill(i));
    }
  }

  /// Swan: northern lights wave across the sky while feathers drift down.
  void aurora() {
    for (var band = 0; band < 3; band++) {
      for (var x = 0.0; x <= s.width; x += 14) {
        final y = s.height * (.16 + band * .13) + sin(x / 70 + v * 7 + band) * 40;
        c.drawLine(Offset(x, y), Offset(x, y + 90 + sin(x / 30 + v * 9) * 35),
            line(band, 13, .28)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      }
    }
    for (var i = 0; i < 24; i++) {
      final at = Offset(r * s.width + sin(v * 5 + i) * 40, s.height * (v * (.7 + r) - r * .5));
      final angle = sin(v * 6 + i) * .8;
      petal(at, 20, angle, Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: .9 * fade));
      c.drawLine(at - dir(angle) * 24, at + dir(angle) * 20, line(0, 1));
    }
  }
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

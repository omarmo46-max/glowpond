import 'dart:async';
import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'models.dart';
import 'theme.dart';

/// Six ranks: name in both languages and the colours of its effects.
const ranks = <(String, String, List<Color>)>[
  ('Seed', 'بذرة', [Color(0xFF8E8E93), Color(0xFF8E8E93)]),
  ('Drop', 'قطرة', [Color(0xFF30B0C7), Color(0xFF64D2FF)]),
  ('Wave', 'موجة', [Color(0xFF0A84FF), Color(0xFF30D5C8)]),
  ('Lotus', 'لوتس', [Color(0xFFFF375F), Color(0xFFBF5AF2)]),
  ('Moon', 'قمر', [Color(0xFF5E5CE6), Color(0xFFBF5AF2), Color(0xFF64D2FF)]),
  ('Legend', 'أسطورة', [Color(0xFFFFD60A), Color(0xFFFF9F0A), Color(0xFFFF375F), Color(0xFFBF5AF2)]),
];

/// A repeating 0..1 value, held still when the person asked for less motion.
class _Spin extends StatefulWidget {
  const _Spin(this.builder);
  final Widget Function(double) builder;
  @override
  State<_Spin> createState() => _SpinState();
}

class _SpinState extends State<_Spin> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(seconds: 3));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    still(context) ? c.stop() : c.repeat();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: c, builder: (_, __) => widget.builder(c.value));
}

// Ranks are asked for in one batch per frame and kept for ten minutes, so a long feed makes few calls.
final _cache = <String, (DateTime, Future<int>)>{};
final _waiting = <String, Completer<int>>{};

Future<int> rankFor(String name) {
  final hit = _cache[name];
  if (hit != null && DateTime.now().difference(hit.$1).inMinutes < 10) return hit.$2;
  final c = _waiting[name] = Completer<int>();
  _cache[name] = (DateTime.now(), c.future);
  if (_waiting.length == 1) Timer(const Duration(milliseconds: 60), _flush);
  return c.future;
}

Future<void> _flush() async {
  final batch = Map.of(_waiting);
  _waiting.clear();
  final names = batch.keys.toList();
  for (var i = 0; i < names.length; i += 40) {
    final part = names.sublist(i, min(i + 40, names.length));
    Map got = const {};
    try {
      got = await api('shop/ranks?names=${Uri.encodeQueryComponent(part.join(','))}') as Map;
    } catch (e) {
      debugPrint('$e');
      part.forEach(_cache.remove); // ask again next time
    }
    for (final n in part) batch[n]!.complete(((got[n] ?? 0) as int).clamp(0, ranks.length - 1));
  }
}

/// Builds with the person's rank, 0 until it is known.
class Ranked extends StatelessWidget {
  const Ranked(this.name, this.builder, {super.key});
  final String? name;
  final Widget Function(BuildContext, int) builder;
  @override
  Widget build(BuildContext context) => name == null || Store.demo
      ? builder(context, 0)
      : FutureBuilder<int>(future: rankFor(name!), builder: (c, s) => builder(c, s.data ?? 0));
}

/// Liquid colour through a name, with a band of white light sweeping across from Lotus up.
Widget rankPaint(int i, Widget child) => i == 0
    ? child
    : _Spin((v) {
        final colors = ranks[i].$3;
        return ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (r) {
              final x = v * 3 - 1.5;
              return LinearGradient(
                begin: Alignment(x - 1, -1),
                end: Alignment(x + 1, 1),
                tileMode: TileMode.mirror,
                colors: [...colors, if (i >= 3) CupertinoColors.white, colors.first],
              ).createShader(r);
            },
            child: child);
      });

/// Frame width divided by its opening, measured from the artwork, for ranks 1 to 5.
const _hole = [1.64, 1.75, 1.88, 1.68, 1.80];

/// The picture inside its rank's frame, with that rank's own moving light. The layout box stays [size].
Widget rankRing(int i, double size, Widget child) {
  if (i == 0) return child;
  final frame = size * 1.4, face = frame / _hole[i - 1] * 1.04;
  return SizedBox.square(
      dimension: size,
      child: OverflowBox(
          maxWidth: frame,
          maxHeight: frame,
          child: _Spin((v) => SizedBox.square(
              dimension: frame,
              child: CustomPaint(
                  foregroundPainter: _Aura(i, v),
                  child: Stack(alignment: Alignment.center, children: [
                    SizedBox.square(dimension: face, child: FittedBox(child: child)),
                    Transform.scale(scale: 1 + .025 * sin(v * 2 * pi), child: Image.asset('assets/art/frames/$i.webp', width: frame, height: frame)),
                  ]))))));
}

class _Aura extends CustomPainter {
  _Aura(this.rank, this.v);
  final int rank;
  final double v;

  @override
  bool shouldRepaint(_Aura old) => old.v != v || old.rank != rank;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.center(Offset.zero), r = size.width * .42, colors = ranks[rank].$3;
    Paint light(Color color, double width, [double alpha = .8]) => Paint()
      ..color = color.withValues(alpha: alpha.clamp(0, 1))
      ..blendMode = BlendMode.plus
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * .6);
    final w = size.width * .045;
    void arc(double radius, double from, double sweep, Paint p) => canvas.drawArc(Rect.fromCircle(center: mid, radius: radius), from, sweep, false, p);
    final turn = v * 2 * pi;

    switch (rank) {
      case 1: // Drop: ripples leaving the water.
        for (var k = 0; k < 3; k++) {
          final t = (v + k / 3) % 1;
          canvas.drawCircle(mid, r * (.9 + t * .35), light(colors.last, w, 1 - t));
        }
      case 2: // Wave: two crests chasing each other.
        for (var k = 0; k < 2; k++) {
          final path = Path();
          for (var n = 0; n <= 40; n++) {
            final a = turn + k * pi + n / 40 * 2.2;
            final p = mid + Offset.fromDirection(a, r * (1.06 + .07 * sin(n * .6 - turn * 3)));
            n == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
          }
          canvas.drawPath(path, light(colors[k], w * 1.3));
        }
      case 3: // Lotus: petals drifting around.
        for (var k = 0; k < 8; k++) {
          canvas.save();
          canvas.translate(mid.dx, mid.dy);
          canvas.rotate(turn / 2 + k * pi / 4);
          final lift = r * (1.1 + .08 * sin(turn * 2 + k));
          canvas.drawOval(Rect.fromCenter(center: Offset(lift, 0), width: w * 3, height: w * 1.4),
              light(colors[k % 2], w, .9)..style = PaintingStyle.fill);
          canvas.restore();
        }
      case 4: // Moon: three comets on crossing orbits.
        for (var k = 0; k < 3; k++) {
          final from = (k.isEven ? turn : -turn) * (k + 1) + k * 2;
          for (var n = 0; n < 6; n++) {
            arc(r * (1 + k * .07), from - n * .22 * (k.isEven ? 1 : -1), .25, light(colors[k], w * (1 - n * .12), .9 - n * .14));
          }
        }
      default: // Legend: breathing rays of every colour and a sweep of white gold.
        for (var k = 0; k < 24; k++) {
          final a = turn / 3 + k * pi / 12;
          final long = .12 + .1 * sin(turn * 3 + k * 1.7).abs();
          canvas.drawLine(mid + Offset.fromDirection(a, r * 1.05), mid + Offset.fromDirection(a, r * (1.05 + long)), light(colors[k % colors.length], w * .8));
        }
        arc(r * .93, turn * 2, .9, light(CupertinoColors.white, w * 2, .7));
    }
  }
}

/// The owner's name and rank on the profile.
class RankFlair extends StatelessWidget {
  const RankFlair(this.username, {super.key});
  final String username;
  @override
  Widget build(BuildContext context) => Ranked(
      username,
      (context, i) => rankPaint(i, Text('$username · ${t(context, ranks[i].$1, ranks[i].$2)}',
          textAlign: TextAlign.center, style: TextStyle(fontSize: 17.0 + i, fontWeight: FontWeight.w800))));
}

const _palettes = [
  [Color(0xFFFF375F), Color(0xFFFF9F0A), Color(0xFFFFD60A), Color(0xFFBF5AF2)],
  [Color(0xFF00F5D4), Color(0xFF00BBF9), Color(0xFF9B5DE5), Color(0xFFF15BB5)],
  [Color(0xFF80FF72), Color(0xFF7EE8FA), Color(0xFF5E5CE6), Color(0xFFFF6EC7)],
];
var _last = -1;

/// Shown once when something locked opens: one of four effects in one of three palettes, never the same effect twice running.
Future<void> celebrate(BuildContext context, String title) {
  final random = Random();
  var effect = random.nextInt(4);
  if (effect == _last) effect = (effect + 1) % 4;
  _last = effect;
  final colors = _palettes[random.nextInt(_palettes.length)];
  return showCupertinoDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (c) => GestureDetector(
          onTap: () => Navigator.pop(c),
          child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: still(c) ? Duration.zero : const Duration(milliseconds: 2200),
              builder: (_, v, __) => CustomPaint(
                  painter: _Burst(effect, colors, v),
                  child: Center(
                      child: Transform.scale(
                          scale: Curves.elasticOut.transform((v * 1.6).clamp(0, 1)),
                          child: Text('🔓\n$title', textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: CupertinoColors.white, decoration: TextDecoration.none))))))));
}

class _Burst extends CustomPainter {
  _Burst(this.kind, this.colors, this.v);
  final int kind;
  final List<Color> colors;
  final double v;

  @override
  bool shouldRepaint(_Burst old) => old.v != v;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.center(Offset.zero), reach = size.longestSide * .75;
    final out = Curves.easeOutCubic.transform(v);
    Paint glow(int i, double width) => Paint()
      ..color = colors[i % colors.length].withValues(alpha: (1 - v * .65).clamp(0, 1))
      ..blendMode = BlendMode.plus
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    Path curve(int points, Offset Function(double) at) {
      final path = Path()..moveTo(at(0).dx, at(0).dy);
      for (var k = 1; k <= points; k++) {
        final p = at(k / points);
        path.lineTo(p.dx, p.dy);
      }
      return path;
    }

    if (kind == 0) {
      // Liquid shockwaves with wobbling edges.
      for (var i = 0; i < 6; i++) {
        final r = reach * (out - i * .1).clamp(0.0, 1.0);
        canvas.drawPath(curve(90, (k) => mid + Offset.fromDirection(k * 2 * pi, r * (1 + .09 * sin(k * 2 * pi * (3 + i) + v * 12)))), glow(i, 16 - i * 2));
      }
    } else if (kind == 1) {
      // A vortex of ribbons opening out.
      for (var i = 0; i < 12; i++) {
        canvas.drawPath(curve(50, (k) => mid + Offset.fromDirection(i * pi / 6 + k * 4 + v * 5, k * reach * out)), glow(i, 9));
      }
    } else if (kind == 2) {
      // Prism blades turning against each other.
      for (var i = 0; i < 18; i++) {
        final a = i * pi / 9 + (i.isEven ? v : -v) * 2;
        canvas.drawLine(mid + Offset.fromDirection(a, reach * out * .3), mid + Offset.fromDirection(a + .35, reach * out), glow(i, i.isEven ? 22 : 8));
      }
    } else {
      // Aurora curtains rising across the screen.
      for (var i = 0; i < 7; i++) {
        final y = size.height * (1.15 - out * (.25 + i * .12));
        canvas.drawPath(curve(60, (k) => Offset(k * size.width, y + sin(k * 7 + v * 9 + i) * 55)), glow(i, 38));
      }
    }
  }
}

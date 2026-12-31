import 'dart:math';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'loading.dart';
import 'models.dart';
import 'theme.dart';

const _names = {
  Fx.rainbow: ('Rainbow Flow', 'قوس قزح'), Fx.neon: ('Neon', 'نيون'), Fx.shine: ('Shine', 'لمعة'),
  Fx.sparkle: ('Sparkle', 'بريق'), Fx.wave: ('Wave', 'موجة'), Fx.fire: ('Fire', 'نار'),
  Fx.ice: ('Ice', 'ثلج'), Fx.glitch: ('Glitch', 'تشويش'), Fx.shake: ('Shake', 'اهتزاز'),
  Fx.typewriter: ('Typewriter', 'آلة كاتبة'), Fx.gradient: ('Gradient Shift', 'تدرج'),
  Fx.spoiler: ('Spoiler', 'حرق أحداث'),
};

String fxName(BuildContext c, Fx f) => t(c, _names[f]!.$1, _names[f]!.$2);

final _rtl = RegExp(r'[\u0590-\u08FF]');

/// Effects wrap a whole run of text, so Arabic letters stay joined.
class FxText extends StatelessWidget {
  const FxText(this.text, this.spans, {super.key});
  final String text;
  final List<Span> spans;
  @override
  Widget build(BuildContext context) {
    final out = <InlineSpan>[];
    var at = 0;
    for (final s in [...spans]..sort((a, b) => a.start - b.start)) {
      if (s.start < at || s.end > text.length) continue;
      out.add(TextSpan(text: text.substring(at, s.start)));
      out.add(WidgetSpan(alignment: PlaceholderAlignment.middle,
          child: _Effect(text.substring(s.start, s.end), s.fx)));
      at = s.end;
    }
    out.add(TextSpan(text: text.substring(at)));
    return Text.rich(TextSpan(children: out));
  }
}

class _Effect extends StatefulWidget {
  const _Effect(this.word, this.fx);
  final String word;
  final Fx fx;
  @override
  State<_Effect> createState() => _EffectState();
}

class _EffectState extends State<_Effect> {
  bool shown = false;

  Widget paint(List<Color> colors, double v, Widget child) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => LinearGradient(colors: colors, tileMode: TileMode.mirror)
            .createShader(r.shift(Offset(r.width * 2 * v, 0))),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final w = Text(widget.word);
    if (widget.fx == Fx.spoiler) {
      return GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          setState(() => shown = !shown);
        },
        child: Semantics(
          label: shown ? null : 'Spoiler',
          excludeSemantics: !shown,
          // Bubbles burst outwards when the spoiler pops.
          child: TweenAnimationBuilder<double>(
            key: ValueKey(shown),
            tween: Tween(begin: shown && !still(context) ? 0 : 1, end: 1),
            duration: const Duration(milliseconds: 450),
            builder: (_, v, __) => CustomPaint(
              foregroundPainter: shown ? _Pop(v) : _Pop(null),
              child: shown ? w : ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 6, sigmaY: 6), child: w),
            ),
          ),
        ),
      );
    }
    final off = still(context);
    // Latin letters move one by one; joined scripts move as a whole word.
    Widget letters(Offset Function(int i) move) {
      if (off) return w;
      if (_rtl.hasMatch(widget.word)) return Transform.translate(offset: move(0), child: w);
      var i = 0;
      return Semantics(
        label: widget.word,
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [
          for (final ch in widget.word.characters) Transform.translate(offset: move(i++), child: Text(ch)),
        ]),
      );
    }

    return Loop(builder: (v) {
      final wave = sin(v * 2 * pi);
      // A short burst once per loop, not constant flashing.
      final jump = !off && v > .82 ? (((v * 40).floor() % 3) - 1) * 2.0 : 0.0;
      return switch (widget.fx) {
        Fx.rainbow => paint(const [pink, yellow, teal, violet, pink], v, w),
        Fx.gradient => paint(const [violet, teal], v, w),
        Fx.fire => paint(const [Color(0xFFFF3D00), yellow, Color(0xFFFF8A00)], v,
            letters((i) => Offset(0, -1.5 * sin(v * 6 * pi + i * 1.7).abs()))),
        Fx.ice => paint(const [Color(0xFF4FA8FF), Color(0xFFBDF4FF), Color(0xFF4FA8FF)], v, w),
        Fx.shine => paint(const [violet, violet, yellow, violet, violet], v, w),
        Fx.neon => Text(widget.word, style: TextStyle(color: teal, shadows: [
            Shadow(color: teal, blurRadius: 6 + 8 * wave.abs()),
            Shadow(color: teal.withValues(alpha: .5), blurRadius: 18),
          ])),
        Fx.wave => letters((i) => Offset(0, 3 * sin(v * 2 * pi - i * .7))),
        Fx.shake => letters((i) => Offset(sin(v * 16 * pi + i * 2), 0)),
        Fx.glitch => Transform.translate(offset: Offset(jump / 2, 0), child: Text(widget.word,
            style: TextStyle(shadows: [
              Shadow(color: pink, offset: Offset(2 + jump, 0)),
              Shadow(color: teal, offset: Offset(-2 - jump, 0)),
            ]))),
        Fx.sparkle => Stack(clipBehavior: Clip.none, children: [
            w,
            for (final (end, top, phase) in const [(-7.0, -6.0, 0.0), (null, -8.0, .33), (6.0, 12.0, .66)])
              PositionedDirectional(end: end, start: end == null ? -4 : null, top: top, child: Opacity(
                  opacity: off ? 1 : sin((v + phase) * pi).abs(),
                  child: const Icon(CupertinoIcons.sparkles, size: 10, color: yellow))),
          ]),
        Fx.typewriter => ClipRect(child: Align(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: off ? 1 : (v * 1.5).clamp(0.0, 1.0),
            child: w)),
        Fx.spoiler => w,
      };
    });
  }
}

/// null = idle bubbles over the hidden word, otherwise the burst progress.
class _Pop extends CustomPainter {
  _Pop(this.v);
  final double? v;
  @override
  void paint(Canvas c, Size s) {
    final k = v ?? 0;
    if (k >= 1) return;
    final paint = Paint()..color = violet.withValues(alpha: .7 * (1 - k));
    for (var i = 0; i < 8; i++) {
      final at = Offset(s.width * (i + .5) / 8, s.height * (i.isEven ? .35 : .65));
      final out = Offset(cos(i * pi / 4), sin(i * pi / 4)) * (18 * k);
      c.drawCircle(at + out, (i % 3 + 2.5) * (1 - k * .5), paint);
    }
  }

  @override
  bool shouldRepaint(_Pop old) => old.v != v;
}

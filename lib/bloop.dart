import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'loading.dart';
import 'theme.dart';

enum Mood { happy, sleepy, surprised, sad, party, wink }

class Bloop extends StatelessWidget {
  const Bloop({super.key, this.mood = Mood.happy, this.size = 120});
  final Mood mood;
  final double size;
  @override
  Widget build(BuildContext context) =>
      // There is no surprised artwork yet.
      BloopArt(mood == Mood.surprised ? 'happy' : mood.name, size: size);
}

/// The rendered mascot with a motion that fits its feeling.
class BloopArt extends StatelessWidget {
  const BloopArt(this.name, {super.key, this.size = 120});
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) {
    if (name == 'happy') return _Frames(_wave, size: size);
    if (name == 'wink') return _Frames(_wink, size: size);
    final image = Image.asset('assets/art/$name.webp',
        width: size, height: size, filterQuality: FilterQuality.medium, semanticLabel: 'Bloop $name');
    return Loop(builder: (v) {
      if (still(context)) return image;
      final wave = sin(v * 2 * pi);
      final hop = name == 'party' ? sin(v * pi).abs() * size * .12 : 0.0;
      final shiver = name == 'frozen' ? sin(v * 24 * pi) * size * .008 : 0.0;
      final lean = name == 'sad' || name == 'lost' ? wave * .025 : 0.0;
      // Breathing: taller and a little thinner, anchored at the feet.
      return Transform.translate(
          offset: Offset(shiver, -hop),
          child: Transform.rotate(angle: lean, alignment: Alignment.bottomCenter,
              child: Transform.scale(scaleX: 1 - .012 * wave, scaleY: 1 + .025 * wave,
                  alignment: Alignment.bottomCenter, child: image)));
    });
  }
}

// (frame file, milliseconds): idle, blink, then a wave or a wink.
const _wave = [('20', 1400), ('11', 80), ('12', 110), ('11', 80), ('20', 900), ('21', 130), ('22', 170), ('23', 170), ('22', 170), ('23', 350), ('21', 130)];
const _wink = [('00', 1100), ('01', 80), ('02', 450), ('03', 600), ('01', 80)];

class _Frames extends StatefulWidget {
  const _Frames(this.frames, {required this.size});
  final List<(String, int)> frames;
  final double size;
  @override
  State<_Frames> createState() => _FramesState();
}

class _FramesState extends State<_Frames> with SingleTickerProviderStateMixin {
  late final total = widget.frames.fold(0, (sum, f) => sum + f.$2);
  late final clock = AnimationController(vsync: this, duration: Duration(milliseconds: total));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final f in widget.frames) {
      precacheImage(AssetImage('assets/art/f/${f.$1}.webp'), context);
    }
    still(context) ? clock.stop() : clock.repeat();
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: clock,
        builder: (_, __) {
          var left = clock.value * total;
          var frame = widget.frames.first.$1;
          for (final (file, ms) in widget.frames) {
            frame = file;
            if ((left -= ms) < 0) break;
          }
          return Image.asset('assets/art/f/$frame.webp',
              width: widget.size, height: widget.size, gaplessPlayback: true, semanticLabel: 'Bloop');
        },
      );
}

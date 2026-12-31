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

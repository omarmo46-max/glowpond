import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'models.dart';
import 'theme.dart';

/// One label per post. Every rule has a time limit, so no post keeps a label for ever.
enum PostBadge { top, trending, rising, honored, fresh }

/// The rules, in order of priority. [age] is in hours.
PostBadge? badgeFor({required int age, required int score, required int awards, bool hidden = false}) {
  // A hidden score must not be guessable from a label.
  if (!hidden) {
    if (age < 168 && score >= 100) return PostBadge.top; // one week
    if (age < 48 && score >= 25 && score / (age + 2) >= 2) return PostBadge.trending; // two days
    if (age < 24 && score >= 5 && score / (age + 1) >= 1) return PostBadge.rising; // one day
  }
  if (age < 72 && awards >= 3) return PostBadge.honored; // three days
  if (age < 6) return PostBadge.fresh; // six hours
  return null;
}

/// Where a post sits in the mixed feed: votes and age, lifted for the people and ponds you follow.
double feedScore({required double weight, required int age, required bool person, required bool pond}) {
  var score = (max(weight, 0) + 2) / pow(age + 2, 1.3);
  if (person) {
    score *= 2.5;
  } else if (pond) {
    score *= 1.8;
  }
  return score;
}

class BadgeChip extends StatefulWidget {
  const BadgeChip(this.badge, {super.key});
  final PostBadge badge;
  @override
  State<BadgeChip> createState() => _BadgeState();
}

class _BadgeState extends State<BadgeChip> with SingleTickerProviderStateMixin {
  late final beat = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Motion stops when the person turned animations off.
    if (still(context)) {
      beat.stop();
    } else if (!beat.isAnimating) {
      beat.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    beat.dispose();
    super.dispose();
  }

  Widget move(Widget icon) => AnimatedBuilder(
        animation: beat,
        child: icon,
        builder: (_, child) {
          final v = Curves.easeInOut.transform(beat.value);
          return switch (widget.badge) {
            // Flame: flickers upwards from its base.
            PostBadge.trending => Transform.scale(scaleX: 1 - v * .08, scaleY: 1 + v * .22, alignment: Alignment.bottomCenter, child: child),
            // Rocket: climbs.
            PostBadge.rising => Transform.translate(offset: Offset(0, 2 - v * 4), child: child),
            // Crown: tilts.
            PostBadge.top => Transform.rotate(angle: (v - .5) * .35, child: child),
            // Sparkle: turns and pulses.
            PostBadge.honored => Transform.rotate(angle: v * .8, child: Transform.scale(scale: .85 + v * .3, child: child)),
            // Sprout: grows.
            PostBadge.fresh => Transform.scale(scale: .8 + v * .25, alignment: Alignment.bottomCenter, child: child),
          };
        },
      );

  @override
  Widget build(BuildContext context) {
    final (icon, label, color) = switch (widget.badge) {
      PostBadge.top => ('👑', t(context, 'Top', 'الأعلى'), const Color(0xFFE0A800)),
      PostBadge.trending => ('🔥', t(context, 'Trending', 'رائج'), const Color(0xFFFF6B35)),
      PostBadge.rising => ('🚀', t(context, 'Rising', 'صاعد'), const Color(0xFF8B6CFF)),
      PostBadge.honored => ('✨', t(context, 'Awarded', 'مميّز'), const Color(0xFFE5558F)),
      PostBadge.fresh => ('🌱', t(context, 'New', 'جديد'), const Color(0xFF2FB36D)),
    };
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: RepaintBoundary(
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
              color: color.withValues(alpha: .14),
              border: Border.all(color: color.withValues(alpha: .35)),
              borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            move(Text(icon, style: const TextStyle(fontSize: 13))),
            const SizedBox(width: 5),
            Text(label, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}

/// The label of [post], or nothing.
Widget postBadge(Post post) {
  final badge = badgeFor(age: post.age, score: post.total, awards: post.awards, hidden: post.scoreHidden);
  return badge == null ? const SizedBox.shrink() : BadgeChip(badge, key: ValueKey(badge));
}

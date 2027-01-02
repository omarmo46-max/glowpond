import 'weekly.dart';
import 'library.dart';
import 'package:flutter/cupertino.dart';
import 'avatar.dart';
import 'models.dart';
import 'stickers.dart';
import 'style.dart';
import 'theme.dart';

const levels = [(0, 'Egg', teal), (10, 'Tadpole', violet), (50, 'Froglet', pink), (200, 'Night Frog', yellow), (1000, 'Legend of the Pond', CupertinoColors.white)];

/// The level's name in the app's language.
String levelName(BuildContext c, int i) =>
    t(c, levels[i].$2, const ['بيضة', 'شرغوف', 'ضفدع صغير', 'ضفدع الليل', 'أسطورة البركة'][i]);

/// A water ring that spreads whenever [value] changes.
class Ripple extends StatelessWidget {
  const Ripple(this.value, {super.key, required this.child});
  final int value;
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: ValueKey(value),
        tween: Tween(begin: value == 0 || still(context) ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 500),
        child: Padding(padding: const EdgeInsets.all(6), child: child),
        builder: (_, v, c) => CustomPaint(painter: _Ring(v), child: c),
      );
}

class _Ring extends CustomPainter {
  _Ring(this.v);
  final double v;
  @override
  void paint(Canvas c, Size s) {
    if (v >= 1) return;
    c.drawCircle(s.center(Offset.zero), 4 + 24 * v,
        Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = teal.withValues(alpha: 1 - v));
  }

  @override
  bool shouldRepaint(_Ring old) => old.v != v;
}

class Progress extends StatefulWidget {
  const Progress(this.store, {super.key});
  final Store store;
  @override
  State<Progress> createState() => _ProgressState();
}

class _ProgressState extends State<Progress> {
  bool commented(List<Comment> list) =>
      list.any((c) => c.author == widget.store.user || commented(c.replies));

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final mine = s.posts.where((p) => p.author == s.user);
    final glow = mine.fold(0, (sum, p) => sum + p.total);
    final at = levels.lastIndexWhere((l) => glow >= l.$1).clamp(0, levels.length - 1);
    final next = at + 1 < levels.length ? levels[at + 1].$1 : null;
    final quests = [
      (t(context, 'Cast a vote', 'صوّت مرة'), s.posts.any((p) => p.vote != 0)),
      (t(context, 'Leave a comment', 'اكتب تعليقاً'), s.posts.any((p) => commented(p.comments))),
      (t(context, 'Make your first post', 'انشر أول منشور'), mine.isNotEmpty),
    ];
    return Column(children: [
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(shape: BoxShape.circle,
            border: Border.all(width: 6, color: levels[at].$3)),
        child: Avatar(s.avatar, size: 100, photo: s.photo, name: s.user),
      ),
      Image.asset('assets/art/level_$at.webp', width: 96, height: 96, semanticLabel: levelName(context, at)),
      Text('${levelName(context, at)}, Glow $glow'),
      if (next != null) Container(
        height: 8, width: 220, margin: const EdgeInsets.all(8),
        alignment: AlignmentDirectional.centerStart,
        color: violet.withValues(alpha: .25),
        child: FractionallySizedBox(widthFactor: (glow / next).clamp(0.0, 1.0),
            child: const ColoredBox(color: teal, child: SizedBox.expand())),
      ),
      // Frames and name effects are chosen on their own page, and saved.
      CupertinoButton(
          onPressed: () => Navigator.of(context, rootNavigator: true)
              .push(CupertinoPageRoute<void>(builder: (_) => const StylePicker())),
          child: Text(t(context, 'Name and frame', 'الاسم والإطار'))),
      for (final q in quests)
        Row(children: [
          Icon(q.$2 ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle),
          const SizedBox(width: 8),
          Text(q.$1),
        ]),
      if (quests.every((q) => q.$2)) const Sticker('gg'),
      CupertinoListTile(
          leading: const Icon(CupertinoIcons.calendar),
          title: Text(t(context, 'Your week', 'ملخص أسبوعك')),
          trailing: const CupertinoListTileChevron(),
          onTap: () => Navigator.of(context, rootNavigator: true)
              .push(CupertinoPageRoute<void>(builder: (_) => const WeekPage()))),
      CupertinoListTile(
          leading: const Icon(CupertinoIcons.rosette),
          title: Text(t(context, 'Achievements', 'الإنجازات')),
          trailing: const CupertinoListTileChevron(),
          onTap: () => Navigator.of(context, rootNavigator: true)
              .push(CupertinoPageRoute<void>(builder: (_) => const AchievementsPage()))),
      CupertinoListTile(
          leading: const Icon(CupertinoIcons.bookmark_fill),
          title: Text(t(context, 'Saved', 'المحفوظات')),
          trailing: const CupertinoListTileChevron(),
          onTap: () => Navigator.of(context, rootNavigator: true)
              .push(CupertinoPageRoute<void>(builder: (_) => const SavedPage()))),
    ]);
  }
}

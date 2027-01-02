import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'effects.dart';
import 'models.dart';
import 'progress.dart';
import 'theme.dart';

/// Glow needed per name effect. Must match NAME_FX on the server.
const nameFxGlow = {
  Fx.neon: 0, Fx.gradient: 0, Fx.shine: 10, Fx.sparkle: 50,
  Fx.rainbow: 50, Fx.fire: 200, Fx.ice: 200, Fx.glitch: 1000,
};

class NameTag extends ConsumerWidget {
  const NameTag(this.name, this.fx, {super.key});
  final String name;
  final Fx? fx;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tag = DefaultTextStyle.merge(
        style: const TextStyle(color: violet, fontWeight: FontWeight.w600),
        child: fx == null ? Text(name) : FxText(name, [Span(0, name.length, fx!)]));
    if (!ref.watch(storeProvider).bots.contains(name)) return tag;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      tag,
      Container(
        margin: const EdgeInsetsDirectional.only(start: 4),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(color: violet.withValues(alpha: .25), borderRadius: BorderRadius.circular(6)),
        child: Text(t(context, 'BOT', 'آلي'), style: const TextStyle(fontSize: 11)),
      ),
    ]);
  }
}

/// A glowing ring in the color of the level that unlocked it.
class Framed extends StatelessWidget {
  const Framed(this.frame, {super.key, required this.child});
  final int frame;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (frame <= 0 || frame >= levels.length) return child;
    final color = levels[frame].$3;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(width: 2, color: color),
          boxShadow: [BoxShadow(color: color.withValues(alpha: .6), blurRadius: 8)]),
      child: child,
    );
  }
}

class StylePicker extends ConsumerWidget {
  const StylePicker({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    // With a server the glow comes from it; the demo adds up local posts.
    final glow = online ? s.glow : s.posts.where((p) => p.author == s.user).fold(0, (n, p) => n + p.total);

    Future<void> save(Fx? fx, int frame) async {
      var ok = !online;
      await sync(context, () async {
        await api('me/style', {'nameFx': fx?.name, 'frame': frame});
        ok = true;
      });
      if (ok) {
        s.change(() {
          s.nameFx = fx;
          s.frame = frame;
        });
      }
    }

    Widget option(Widget label, bool chosen, int need, VoidCallback pick) => CupertinoListTile(
        title: label,
        subtitle: glow >= need ? null : Text('${t(context, 'Unlocks at Glow', 'يُفتح عند توهج')} $need'),
        trailing: Icon(glow < need ? CupertinoIcons.lock_fill : chosen ? CupertinoIcons.checkmark_alt : null),
        onTap: glow < need ? null : pick);

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Name and frame', 'الاسم والإطار'))),
      child: SafeArea(child: ListView(children: [
        CupertinoListSection.insetGrouped(header: Text(t(context, 'Name effect', 'تأثير الاسم')), children: [
          option(Text(t(context, 'Plain', 'بدون')), s.nameFx == null, 0, () => save(null, s.frame)),
          for (final e in nameFxGlow.entries)
            option(NameTag(s.user ?? 'Bloop', e.key), s.nameFx == e.key, e.value, () => save(e.key, s.frame)),
        ]),
        CupertinoListSection.insetGrouped(header: Text(t(context, 'Avatar frame', 'إطار الأفاتار')), children: [
          for (var i = 0; i < levels.length; i++)
            option(Text(i == 0 ? t(context, 'No frame', 'بدون إطار') : levelName(context, i), style: TextStyle(color: i == 0 ? null : levels[i].$3)),
                s.frame == i, levels[i].$1, () => save(s.nameFx, i)),
        ]),
      ])),
    );
  }
}

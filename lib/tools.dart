import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'bloop.dart';
import 'circle.dart';
import 'discover.dart';
import 'feed.dart';
import 'models.dart';
import 'motion.dart';
import 'rewards.dart';
import 'theme.dart';

/// Hashtags in any language, most used first.
List<MapEntry<String, int>> trendingTags(Iterable<String> texts) {
  final count = <String, int>{};
  for (final text in texts) {
    // One post counts a tag once, so repeating it does not push it up.
    final tags = {for (final m in RegExp(r'#([\p{L}\p{N}_]{2,30})', unicode: true).allMatches(text)) m[1]!.toLowerCase()};
    for (final tag in tags) {
      count[tag] = (count[tag] ?? 0) + 1;
    }
  }
  return count.entries.toList()..sort((a, b) => b.value - a.value);
}

const _moods = {'happy': ('Happy', 'سعيد'), 'sleepy': ('Sleepy', 'نعسان'), 'party': ('Party', 'محتفل'), 'sad': ('Low', 'حزين')};

Mood moodOf(Set<String> flags) => Mood.values.firstWhere((m) => flags.contains('mood:${m.name}'), orElse: () => Mood.happy);

void _open(BuildContext context, Widget page) =>
    Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(builder: (_) => page));

Widget _page(BuildContext context, String title, List<Widget> children) => CupertinoPageScaffold(
    navigationBar: CupertinoNavigationBar(middle: Text(title)),
    child: SafeArea(child: ListView(children: children)));

Widget _empty(BuildContext context) => Padding(
    padding: const EdgeInsets.all(32),
    child: Column(children: [
      const Bloop(mood: Mood.sleepy),
      Text(t(context, 'Nothing here yet.', 'لا شيء هنا بعد.')),
    ]));

Widget _post(BuildContext context, Post p) => CupertinoListTile(
    title: Text(p.text, maxLines: 2, overflow: TextOverflow.ellipsis),
    subtitle: Text('p/${p.pond} · ${p.author} · ${p.total}'),
    trailing: const CupertinoListTileChevron(),
    onTap: () => _open(context, PostPage(p)));

class Tools extends ConsumerWidget {
  const Tools({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    Widget row(String en, String ar, VoidCallback onTap, [IconData icon = CupertinoIcons.sparkles]) => CupertinoListTile(
        leading: Icon(icon), title: Text(t(context, en, ar)), trailing: const CupertinoListTileChevron(), onTap: onTap);
    Widget toggle(String en, String ar, String flag) => CupertinoListTile(
        title: Text(t(context, en, ar)),
        trailing: CupertinoSwitch(
            value: s.flags.contains(flag),
            onChanged: (v) => s.change(() => v ? s.flags.add(flag) : s.flags.remove(flag))));
    return _page(context, t(context, 'Explore and tools', 'استكشاف وأدوات'), [
      // 1. The person's own Bloop mood.
      Center(child: Bloop(mood: moodOf(s.flags), size: 120)),
      Wrap(alignment: WrapAlignment.center, children: [
        for (final MapEntry(:key, :value) in _moods.entries)
          CupertinoButton(
              padding: const EdgeInsets.all(10),
              onPressed: () => s.change(() => s.flags
                ..removeWhere((f) => f.startsWith('mood:'))
                ..add('mood:$key')),
              child: Text(t(context, value.$1, value.$2),
                  style: TextStyle(fontWeight: moodOf(s.flags).name == key ? FontWeight.w800 : FontWeight.w400))),
      ]),
      CupertinoListSection.insetGrouped(children: [
        row('Trending tags', 'هاشتاجات رائجة', () => _open(context, const _Tags()), CupertinoIcons.number),
        row('Top posts', 'أفضل المنشورات', () => _open(context, const _Top()), CupertinoIcons.chart_bar_fill),
        row('Top people', 'أنشط الأشخاص', () => _open(context, const _People()), CupertinoIcons.person_3_fill),
        row('Find ponds', 'اكتشف برك', () => _open(context, const _Ponds()), CupertinoIcons.compass_fill),
        row('Surprise me', 'فاجئني', () {
          final posts = s.visible.toList()..shuffle();
          if (posts.isEmpty) {
            toast(context, t(context, 'No posts yet', 'لا منشورات بعد'));
          } else {
            _open(context, PostPage(posts.first));
          }
        }, CupertinoIcons.shuffle),
        row('Reading history', 'سجل المشاهدة', () => _open(context, const _History()), CupertinoIcons.clock_fill),
        row('Sticker rewards', 'مكافآت الملصقات', () => _open(context, const _Rewards()), CupertinoIcons.gift_fill),
        row('Invite a friend', 'ادعُ صديقاً', () {
          Clipboard.setData(ClipboardData(text: t(context,
              'Join me on Glowpond. Find me as @${s.user}.', 'انضم لي في Glowpond. ستجدني باسم @${s.user}.')));
          toast(context, t(context, 'Invite copied ✓', 'تم نسخ الدعوة ✓'));
        }, CupertinoIcons.person_add_solid),
      ]),
      const DiscoverSection(),
      const CircleSection(),
      CupertinoListSection.insetGrouped(children: [
        toggle('Comfortable reading', 'قراءة مريحة', 'reading'),
        toggle('Break reminder every 30 minutes', 'تذكير بالراحة كل 30 دقيقة', 'break'),
      ]),
    ]);
  }
}

class _Tags extends ConsumerWidget {
  const _Tags();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(storeProvider).visible.toList();
    final tags = trendingTags(posts.map((p) => p.text)).take(30).toList();
    return _page(context, t(context, 'Trending tags', 'هاشتاجات رائجة'), [
      if (tags.isEmpty) _empty(context),
      for (final tag in tags)
        CupertinoListTile(
            title: Text('#${tag.key}'),
            additionalInfo: Text('${tag.value}'),
            trailing: const CupertinoListTileChevron(),
            onTap: () => _open(context, Builder(builder: (c) => _page(c, '#${tag.key}', [
                  for (final p in posts.where((p) => trendingTags([p.text]).any((e) => e.key == tag.key))) _post(c, p),
                ])))),
    ]);
  }
}

class _Top extends ConsumerWidget {
  const _Top();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(storeProvider).visible.toList()..sort((a, b) => b.total - a.total);
    return _page(context, t(context, 'Top posts', 'أفضل المنشورات'), [
      if (posts.isEmpty) _empty(context),
      for (final p in posts.take(20)) _post(context, p),
    ]);
  }
}

class _People extends ConsumerWidget {
  const _People();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final score = <String, int>{};
    for (final p in ref.watch(storeProvider).visible) {
      score[p.author] = (score[p.author] ?? 0) + p.total;
    }
    final people = score.entries.toList()..sort((a, b) => b.value - a.value);
    return _page(context, t(context, 'Top people', 'أنشط الأشخاص'), [
      if (people.isEmpty) _empty(context),
      for (final (i, e) in people.take(20).indexed)
        CupertinoListTile(
            leading: Text(i < 3 ? const ['🥇', '🥈', '🥉'][i] : '${i + 1}'),
            title: Text(e.key),
            additionalInfo: Text('${e.value}')),
    ]);
  }
}

class _Ponds extends ConsumerWidget {
  const _Ponds();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final others = [for (final p in s.ponds.keys) if (!s.joined.contains(p)) p];
    return _page(context, t(context, 'Find ponds', 'اكتشف برك'), [
      if (others.isEmpty) _empty(context),
      for (final pond in others)
        CupertinoListTile(
            title: Text('p/$pond'),
            subtitle: Text(s.ponds[pond] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () async {
                  try {
                    if (online) await api('ponds/$pond/join', {});
                    s.change(() => s.joined.add(pond));
                  } catch (e) {
                    debugPrint('$e');
                    if (context.mounted) toast(context, t(context, 'Could not join', 'تعذر الانضمام'));
                  }
                },
                child: Text(t(context, 'Join', 'انضم')))),
    ]);
  }
}

class _History extends ConsumerWidget {
  const _History();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final byId = {for (final p in s.visible) if (p.id != null) p.id!: p};
    final seen = [for (final id in s.read.toList().reversed) if (byId[id] != null) byId[id]!];
    return _page(context, t(context, 'Reading history', 'سجل المشاهدة'), [
      if (seen.isEmpty) _empty(context),
      for (final p in seen) _post(context, p),
      if (s.read.isNotEmpty)
        CupertinoButton(
            onPressed: () => s.change(s.read.clear),
            child: Text(t(context, 'Clear history', 'مسح السجل'),
                style: const TextStyle(color: CupertinoColors.destructiveRed))),
    ]);
  }
}

class _Rewards extends ConsumerWidget {
  const _Rewards();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final best = bestStreak(ref.watch(storeProvider).days);
    return _page(context, t(context, 'Sticker rewards', 'مكافآت الملصقات'), [
      for (final MapEntry(:key, :value) in rewards.entries)
        CupertinoListTile(
            title: Text(best >= value
                ? t(context, 'Unlocked ✓', 'مفتوح ✓')
                : t(context, '${value - best} more days in a row', 'باقي ${value - best} يوم متتالي')),
            subtitle: Text(key.replaceFirst('bloop_', 'Bloop ')),
            additionalInfo: Text('${best > value ? value : best}/$value')),
    ]);
  }
}

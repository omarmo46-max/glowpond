import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'feed.dart';
import 'models.dart';
import 'motion.dart';
import 'stickers.dart';
import 'theme.dart';

/// The Monday that starts the week of [d], as yyyy-mm-dd.
String weekKey(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1)).toIso8601String().substring(0, 10);

int daysLeft(DateTime event, DateTime now) =>
    DateTime.utc(event.year, event.month, event.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

DateTime _postedAt(Post p) => p.at ?? DateTime.now().subtract(Duration(hours: p.age));

/// The pond with the most score in the week that starts at [key].
String? weekWinner(Iterable<Post> posts, String key) {
  final score = <String, double>{};
  for (final p in posts.where((p) => weekKey(_postedAt(p)) == key)) {
    score[p.pond] = (score[p.pond] ?? 0) + p.weight;
  }
  return score.isEmpty ? null : (score.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
}

void _open(BuildContext context, Widget page) =>
    Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(builder: (_) => page));

Widget _page(String title, List<Widget> children) => CupertinoPageScaffold(
    navigationBar: CupertinoNavigationBar(middle: Text(title)),
    child: SafeArea(child: ListView(children: children)));

Widget _note(String text) => Padding(padding: const EdgeInsets.all(24), child: Text(text, textAlign: TextAlign.center));

Widget _post(BuildContext context, Post p) => CupertinoListTile(
    title: Text(p.text, maxLines: 2, overflow: TextOverflow.ellipsis),
    subtitle: Text('p/${p.pond} · ${p.author}'),
    trailing: const CupertinoListTileChevron(),
    onTap: () => _open(context, PostPage(p)));

class CircleSection extends ConsumerWidget {
  const CircleSection({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget row(String en, String ar, IconData icon, Widget page) => CupertinoListTile(
        leading: Icon(icon),
        title: Text(t(context, en, ar)),
        trailing: const CupertinoListTileChevron(),
        onTap: () => _open(context, page));
    return CupertinoListSection.insetGrouped(children: [
      row('Friends activity', 'نشاط الأصدقاء', CupertinoIcons.person_2_fill, const _Friends()),
      row('People to follow', 'أشخاص للمتابعة', CupertinoIcons.person_badge_plus_fill, const _Suggest()),
      row('Send a gift', 'أرسل هدية', CupertinoIcons.gift_fill, const _Gift()),
      row('Weekly guess', 'توقّع الأسبوع', CupertinoIcons.question_diamond_fill, const _Guess()),
      row('Pond champions', 'أبطال البرك', CupertinoIcons.star_circle_fill, const _Champions()),
      row('Browse by tag', 'تصفح حسب الوسم', CupertinoIcons.tag_fill, const _Flairs()),
      row('Mentions of me', 'أين ذكروني', CupertinoIcons.at, const _Mentions()),
      row('Countdowns', 'العد التنازلي', CupertinoIcons.timer_fill, const _Events()),
    ]);
  }
}

class _Friends extends ConsumerStatefulWidget {
  const _Friends();
  @override
  ConsumerState<_Friends> createState() => _FriendsState();
}

class _FriendsState extends ConsumerState<_Friends> {
  var closeOnly = false;
  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    bool close(String n) => s.flags.contains('close:$n');
    final posts = s.visible.where((p) => s.following.contains(p.author) && (!closeOnly || close(p.author))).toList()
      ..sort((a, b) => _postedAt(b).compareTo(_postedAt(a)));
    return _page(t(context, 'Friends', 'الأصدقاء'), [
      CupertinoListTile(
          title: Text(t(context, 'Close friends only', 'المقربون فقط')),
          trailing: CupertinoSwitch(value: closeOnly, onChanged: (v) => setState(() => closeOnly = v))),
      // The star marks a close friend; the list stays on this device.
      for (final name in s.following)
        CupertinoListTile(
            title: Text(name),
            trailing: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => s.change(() => close(name) ? s.flags.remove('close:$name') : s.flags.add('close:$name')),
                child: Icon(close(name) ? CupertinoIcons.star_fill : CupertinoIcons.star,
                    color: yellow, semanticLabel: 'Close friend'))),
      if (posts.isEmpty) _note(t(context, 'Follow people to see their posts here.', 'تابع أشخاصاً لترى منشوراتهم هنا.')),
      for (final p in posts.take(30)) _post(context, p),
    ]);
  }
}

class _Suggest extends ConsumerWidget {
  const _Suggest();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final score = <String, int>{};
    for (final p in s.visible) {
      if (p.author != s.user && !s.following.contains(p.author) && s.joined.contains(p.pond)) {
        score[p.author] = (score[p.author] ?? 0) + 1;
      }
    }
    final people = score.keys.toList()..sort((a, b) => score[b]! - score[a]!);
    return _page(t(context, 'People to follow', 'أشخاص للمتابعة'), [
      if (people.isEmpty) _note(t(context, 'No suggestions yet.', 'لا اقتراحات بعد.')),
      for (final name in people.take(20))
        CupertinoListTile(
            title: Text(name),
            subtitle: Text(t(context, 'Posts in your ponds', 'ينشر في بركك')),
            trailing: CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () async {
                  try {
                    if (online) await api('users/$name/follow', {});
                    s.change(() => s.following.add(name));
                  } catch (e) {
                    debugPrint('$e');
                    if (context.mounted) toast(context, t(context, 'Try again', 'حاول مرة أخرى'));
                  }
                },
                child: Text(t(context, 'Follow', 'متابعة')))),
    ]);
  }
}

class _Gift extends ConsumerStatefulWidget {
  const _Gift();
  @override
  ConsumerState<_Gift> createState() => _GiftState();
}

class _GiftState extends ConsumerState<_Gift> {
  var busy = false;

  Future<void> send(String name) async {
    final sticker = await pickSticker(context);
    if (sticker == null || !mounted) return;
    if (!online) {
      toast(context, t(context, 'Gifts need the server', 'الهدايا تحتاج السيرفر'));
      return;
    }
    setState(() => busy = true);
    try {
      final r = await api('dms/${Uri.encodeComponent(name)}', {});
      await api('chat/dm:${r['id']}', {'text': ':$sticker:'});
      if (mounted) toast(context, t(context, 'Gift sent 🎁', 'وصلت الهدية 🎁'));
    } catch (e) {
      debugPrint('$e');
      if (mounted) toast(context, t(context, 'Could not send', 'تعذر الإرسال'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    return _page(t(context, 'Send a gift', 'أرسل هدية'), [
      if (s.following.isEmpty) _note(t(context, 'Follow someone first.', 'تابع شخصاً أولاً.')),
      for (final name in s.following)
        CupertinoListTile(
            title: Text(name),
            trailing: busy ? const CupertinoActivityIndicator() : const Icon(CupertinoIcons.gift),
            onTap: busy ? null : () => send(name)),
    ]);
  }
}

class _Guess extends ConsumerWidget {
  const _Guess();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final now = DateTime.now();
    final week = weekKey(now), last = weekKey(DateTime(now.year, now.month, now.day - 7));
    String? guessOf(String w) {
      for (final f in s.flags) {
        if (f.startsWith('guess:$w:')) return f.substring('guess:$w:'.length);
      }
      return null;
    }

    final mine = guessOf(week), before = guessOf(last), winner = weekWinner(s.visible, last);
    return _page(t(context, 'Weekly guess', 'توقّع الأسبوع'), [
      _note(t(context, 'Which pond will shine most this week?', 'أي بركة ستتوهج أكثر هذا الأسبوع؟')),
      if (before != null && winner != null)
        _note(before == winner
            ? t(context, 'Last week you guessed right 🎉', 'كان توقعك الأسبوع الماضي صحيحاً 🎉')
            : t(context, 'Last week the winner was p/$winner', 'الفائز الأسبوع الماضي p/$winner')),
      for (final pond in s.ponds.keys)
        CupertinoListTile(
            title: Text('p/$pond'),
            trailing: mine == pond ? const Icon(CupertinoIcons.checkmark_alt, color: teal) : null,
            onTap: () => s.change(() => s.flags
              ..removeWhere((f) => f.startsWith('guess:$week:'))
              ..add('guess:$week:$pond'))),
    ]);
  }
}

class _Champions extends ConsumerWidget {
  const _Champions();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final from = DateTime.now().subtract(const Duration(days: 30));
    final ponds = <String, Map<String, double>>{};
    for (final p in ref.watch(storeProvider).visible.where((p) => _postedAt(p).isAfter(from))) {
      final scores = ponds.putIfAbsent(p.pond, () => {});
      scores[p.author] = (scores[p.author] ?? 0) + p.weight;
    }
    return _page(t(context, 'Champions this month', 'أبطال الشهر'), [
      if (ponds.isEmpty) _note(t(context, 'No posts this month.', 'لا منشورات هذا الشهر.')),
      for (final MapEntry(:key, :value) in ponds.entries)
        CupertinoListTile(
            leading: const Text('🏆'),
            title: Text(value.entries.reduce((a, b) => b.value > a.value ? b : a).key),
            subtitle: Text('p/$key')),
    ]);
  }
}

class _Flairs extends ConsumerWidget {
  const _Flairs();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(storeProvider).visible.toList();
    final flairs = {for (final p in posts) if ((p.flair ?? '').isNotEmpty) p.flair!};
    return _page(t(context, 'Tags', 'الوسوم'), [
      if (flairs.isEmpty) _note(t(context, 'No tagged posts yet.', 'لا منشورات موسومة بعد.')),
      for (final flair in flairs)
        CupertinoListTile(
            title: Text(flair),
            additionalInfo: Text('${posts.where((p) => p.flair == flair).length}'),
            trailing: const CupertinoListTileChevron(),
            onTap: () => _open(context, Builder(builder: (c) => _page(flair, [
                  for (final p in posts.where((p) => p.flair == flair)) _post(c, p),
                ])))),
    ]);
  }
}

class _Mentions extends ConsumerWidget {
  const _Mentions();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final tag = RegExp('@${RegExp.escape(s.user ?? '')}(?![a-z0-9_])', caseSensitive: false);
    final posts = s.visible.where((p) => s.user != null && tag.hasMatch(p.text)).toList();
    return _page(t(context, 'Mentions', 'الإشارات'), [
      if (posts.isEmpty) _note(t(context, 'No posts mention you yet.', 'لا منشورات تذكرك بعد.')),
      for (final p in posts) _post(context, p),
    ]);
  }
}

class _Events extends ConsumerStatefulWidget {
  const _Events();
  @override
  ConsumerState<_Events> createState() => _EventsState();
}

class _EventsState extends ConsumerState<_Events> {
  final name = TextEditingController();
  var date = DateTime.now();

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final events = s.flags.where((f) => f.startsWith('event:')).toList()..sort();
    return _page(t(context, 'My countdowns', 'مواعيدي'), [
      Padding(
          padding: const EdgeInsets.all(12),
          child: CupertinoTextField(controller: name, placeholder: t(context, 'Event name', 'اسم الحدث'))),
      SizedBox(height: 140, child: CupertinoDatePicker(
          mode: CupertinoDatePickerMode.date, initialDateTime: date, onDateTimeChanged: (d) => date = d)),
      CupertinoButton(
          onPressed: () {
            // Commas and bars separate the saved text.
            final title = name.text.replaceAll(RegExp('[,|]'), ' ').trim();
            if (title.isEmpty) return;
            s.change(() => s.flags.add('event:${date.toIso8601String().substring(0, 10)}|$title'));
            name.clear();
          },
          child: Text(t(context, 'Add', 'إضافة'))),
      for (final event in events)
        Builder(builder: (context) {
          final parts = event.substring(6).split('|');
          final left = daysLeft(DateTime.parse(parts[0]), DateTime.now());
          return CupertinoListTile(
              title: Text(parts[1]),
              subtitle: Text(left > 0
                  ? t(context, '$left days left', 'باقي $left يوم')
                  : left == 0 ? t(context, 'Today 🎉', 'اليوم 🎉') : t(context, 'Passed', 'انتهى')),
              trailing: CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => s.change(() => s.flags.remove(event)),
                  child: Icon(CupertinoIcons.delete, semanticLabel: t(context, 'Remove', 'إزالة'))));
        }),
    ]);
  }
}

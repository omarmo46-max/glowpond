import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'smart.dart';
import 'browse.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'bloop.dart';
import 'feed.dart';
import 'models.dart';
import 'ponds.dart';
import 'profile.dart';
import 'theme.dart';
import 'tools.dart' show Tools;

class Search extends ConsumerStatefulWidget {
  const Search({super.key});
  @override
  ConsumerState<Search> createState() => _SearchState();
}

class _SearchState extends ConsumerState<Search> {
  var q = '';
  String? pond;
  DateTime? from, to;
  Timer? wait;

  String get dates => '${from == null ? '' : '&from=${from!.toUtc().toIso8601String()}'}'
      // The last day counts in full.
      '${to == null ? '' : '&to=${DateTime(to!.year, to!.month, to!.day, 23, 59, 59, 999).toUtc().toIso8601String()}'}';

  bool inDates(Post p) {
    final at = p.at ?? DateTime.now().subtract(Duration(hours: p.age));
    return (from == null || !at.isBefore(from!)) && (to == null || at.isBefore(DateTime(to!.year, to!.month, to!.day + 1)));
  }

  Future<void> pickDate(bool start) async {
    final now = DateTime.now();
    final first = start ? DateTime(2020) : from ?? DateTime(2020);
    final last = start ? to ?? now : now;
    var chosen = (start ? from : to) ?? last;
    final ok = await showCupertinoModalPopup<bool>(
        context: context,
        builder: (c) => Container(
              height: 300,
              color: CupertinoTheme.of(c).scaffoldBackgroundColor,
              child: SafeArea(top: false, child: Column(children: [
                CupertinoButton(onPressed: () => Navigator.pop(c, true), child: Text(t(c, 'Done', 'تم'))),
                Expanded(child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.date,
                    initialDateTime: chosen,
                    minimumDate: first,
                    maximumDate: last,
                    onDateTimeChanged: (d) => chosen = d)),
              ])),
            ));
    if (ok != true || !mounted) return;
    final day = DateTime(chosen.year, chosen.month, chosen.day);
    setState(() => start ? from = day : to = day);
    ask();
  }
  Map? remote; // server results for the current words
  var kind = 0; // 0 all, 1 posts, 2 ponds, 3 people, 4 comments
  var failed = false;
  final box = TextEditingController();

  void remember(String words) {
    if (words.length < 2) return;
    // Commas separate the stored list. The newest is kept last.
    final s = ref.read(storeProvider), kept = words.replaceAll(',', ' ');
    s.change(() {
      s.recentSearches
        ..remove(kept)
        ..add(kept);
      while (s.recentSearches.length > 8) {
        s.recentSearches.remove(s.recentSearches.first);
      }
    });
  }

  /// Asks the server shortly after typing stops, and ignores late answers.
  void ask() {
    wait?.cancel();
    setState(() {
      remote = null;
      failed = false;
    });
    if (!online || q.length < 2) return;
    wait = Timer(const Duration(milliseconds: 400), () async {
      final words = q, where = pond, range = dates;
      bool current() => mounted && words == q && where == pond && range == dates;
      await sync(context, () async {
        // The server takes 50 characters at most; a longer paste searches its start.
        final term = words.length > 50 ? words.substring(0, 50) : words;
        final r = await api('search?q=${Uri.encodeQueryComponent(term)}${where == null ? '' : '&pond=$where'}$range') as Map;
        if (current()) setState(() => remote = r);
      });
      // No answer for the words still in the box: offer another try.
      if (current() && remote == null) setState(() => failed = true);
    });
  }

  @override
  void dispose() {
    wait?.cancel();
    box.dispose();
    super.dispose();
  }

  void open(Widget page) =>
      Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(builder: (_) => page));

  List<Widget> serverResults() {
    final r = remote;
    if (failed) return [CupertinoButton(onPressed: ask, child: Text(t(context, 'Retry', 'إعادة المحاولة')))];
    if (r == null) return [if (q.length >= 2) const Padding(padding: EdgeInsets.all(24), child: CupertinoActivityIndicator())];
    final s = ref.read(storeProvider);
    final posts = (r['posts'] as List).where((p) => !s.blocked.contains(p['author'])).toList();
    final comments = ((r['comments'] ?? []) as List).where((c) => !s.blocked.contains(c['author'])).toList();
    Future<void> openPost(String id) => sync(context, () async {
          final post = await fetchPost(s, id);
          if (mounted) open(PostPage(post));
        });
    return [
      for (final String name in kind == 0 || kind == 2 ? r['ponds'] : const [])
        CupertinoListTile(title: Text('p/$name'), trailing: const CupertinoListTileChevron(), onTap: () => open(PondPage(name))),
      for (final String name in kind == 0 || kind == 3 ? r['users'] : const [])
        if (!s.blocked.contains(name))
          CupertinoListTile(title: Text(name), trailing: const CupertinoListTileChevron(), onTap: () => open(UserPage(name))),
      for (final p in kind <= 1 ? posts : const [])
        CupertinoListTile(
            title: Text(p['text']),
            subtitle: Text('p/${p['pond']} · ${p['author']}'),
            onTap: () => sync(context, () async {
                  final post = await fetchPost(s, p['id']);
                  if (mounted) open(PostPage(post));
                })),
      for (final c in kind == 0 || kind == 4 ? comments : const [])
        CupertinoListTile(
            leading: const Icon(CupertinoIcons.chat_bubble),
            title: Text(c['text'], maxLines: 2),
            subtitle: Text('p/${c['pond']} · ${c['author']}'),
            onTap: () => openPost(c['postId'])),
      if ((kind == 4 && comments.isEmpty) || (kind == 1 && posts.isEmpty) || (kind == 2 && (r['ponds'] as List).isEmpty) || (kind == 3 && (r['users'] as List).isEmpty) ||
          (kind == 0 && comments.isEmpty && posts.isEmpty && (r['ponds'] as List).isEmpty && (r['users'] as List).isEmpty))
        const Center(child: Bloop(mood: Mood.surprised)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final found = ref.watch(storeProvider).visible.where(
        (p) => q.isNotEmpty && inDates(p) && (pond == null || p.pond == pond) && '${p.text} ${p.pond} ${p.author}'.toLowerCase().contains(q));
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Search', 'بحث'))),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        CupertinoSearchTextField(
            controller: box,
            onSubmitted: (v) => setState(() => remember(v.trim().toLowerCase())),
            onChanged: (v) {
              q = v.trim().toLowerCase();
              ask();
              setState(() {});
            }),
        // Commas separate the stored list, so they are not saved.
        if (q.length >= 2 && !ref.watch(storeProvider).searches.contains(q.replaceAll(',', ' ')))
          CupertinoButton(
              onPressed: () {
                final s = ref.read(storeProvider);
                s.change(() => s.searches.add(q.replaceAll(',', ' ')));
              },
              child: Text(t(context, 'Save this search', 'احفظ هذا البحث'))),
        if (q.isEmpty && ref.watch(storeProvider).searches.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 4),
              child: Text(t(context, 'Saved searches', 'عمليات البحث المحفوظة'), style: const TextStyle(fontWeight: FontWeight.w700))),
        if (q.isEmpty)
          for (final words in ref.watch(storeProvider).searches)
            CupertinoListTile(
                title: Text(words),
                leading: const Icon(CupertinoIcons.bookmark),
                onTap: () {
                  box.text = q = words;
                  ask();
                  setState(() {});
                },
                trailing: CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      final s = ref.read(storeProvider);
                      s.change(() => s.searches.remove(words));
                    },
                    child: const Icon(CupertinoIcons.delete, semanticLabel: 'Remove'))),
        if (didYouMean(q, [...ref.watch(storeProvider).ponds.keys, for (final e in trendingTags(ref.watch(storeProvider).visible)) e.key])
            case final guess?)
          CupertinoButton(
              onPressed: () {
                box.text = q = guess;
                ask();
                setState(() {});
              },
              child: Text(t(context, 'Did you mean $guess?', 'هل تقصد $guess؟'))),
        if (q.isNotEmpty)
          Wrap(children: [
            for (final pond in ref.watch(storeProvider).ponds.keys.where((p) => p.toLowerCase().startsWith(q)).take(4))
              CupertinoButton(onPressed: () => open(PondPage(pond)), child: Text('p/$pond')),
            for (final e in trendingTags(ref.watch(storeProvider).visible)
                .where((e) => e.key.startsWith(q.replaceFirst('#', '')))
                .take(4))
              CupertinoButton(
                  onPressed: () => open(PostList('#${e.key}', (p) => hashtags(p.text).contains(e.key))),
                  child: Text('#${e.key}')),
          ]),
        if (q.isEmpty)
          CupertinoListTile(
              leading: const Icon(CupertinoIcons.compass_fill),
              title: Text(t(context, 'Explore and tools', 'استكشاف وأدوات')),
              trailing: const CupertinoListTileChevron(),
              onTap: () => Navigator.of(context, rootNavigator: true)
                  .push(CupertinoPageRoute<void>(builder: (_) => const Tools()))),
        if (q.isEmpty && ref.watch(storeProvider).recentSearches.isNotEmpty)
          Wrap(children: [
            for (final words in ref.watch(storeProvider).recentSearches.toList().reversed)
              CupertinoButton(
                  padding: const EdgeInsets.all(8),
                  onPressed: () {
                    box.text = words;
                    q = words;
                    ask();
                  },
                  child: Text('↺ $words')),
            CupertinoButton(
                padding: const EdgeInsets.all(8),
                onPressed: () {
                  final s = ref.read(storeProvider);
                  s.change(() => s.recentSearches.clear());
                },
                child: Text(t(context, 'Clear recent', 'مسح الأخيرة'))),
          ]),
        if (online && q.length >= 2)
          CupertinoSlidingSegmentedControl<int>(
            groupValue: kind,
            onValueChanged: (v) => setState(() => kind = v!),
            children: {
              0: Text(t(context, 'All', 'الكل')), 1: Text(t(context, 'Posts', 'منشورات')),
              2: Text(t(context, 'Ponds', 'برك')), 3: Text(t(context, 'People', 'أشخاص')),
              4: Text(t(context, 'Replies', 'الردود')),
            },
          ),
        Wrap(children: [
          for (final name in ref.watch(storeProvider).ponds.keys)
            CupertinoButton(
                padding: const EdgeInsets.all(8),
                onPressed: () {
                  pond = pond == name ? null : name;
                  ask();
                },
                child: Text('${pond == name ? '✓ ' : ''}p/$name')),
        ]),
        if (q.isNotEmpty)
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final start in [true, false])
              CupertinoButton(
                  padding: const EdgeInsets.all(8),
                  onPressed: () => pickDate(start),
                  child: Text('${start ? t(context, 'From', 'من') : t(context, 'To', 'إلى')}: '
                      '${(start ? from : to)?.toString().substring(0, 10) ?? t(context, 'any', 'أي وقت')}')),
            if (from != null || to != null)
              CupertinoButton(
                  padding: const EdgeInsets.all(8),
                  onPressed: () {
                    setState(() => from = to = null);
                    ask();
                  },
                  child: Text(t(context, 'Clear dates', 'مسح التاريخ'))),
          ]),
        if (online)
          ...serverResults()
        else ...[
          for (final p in found) PostCard(p, key: ObjectKey(p)),
          if (q.isNotEmpty && found.isEmpty) const Center(child: Bloop(mood: Mood.surprised)),
        ],
      ])),
    );
  }
}

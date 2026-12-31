import 'package:flutter/cupertino.dart';
import 'more.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'extras_pages.dart';
import 'api.dart';
import 'for_you.dart';
import 'contests.dart';
import 'feed.dart';
import 'models.dart';
import 'theme.dart';

/// Posts newer than [hours], best first.
List<Post> topPosts(Iterable<Post> posts, int hours) =>
    posts.where((p) => p.age < hours).toList()..sort((a, b) => b.total.compareTo(a.total));

/// True when the comment or any reply under it mentions [query] (lower case) in its text or author.
bool commentMatches(Comment c, String query) =>
    query.isEmpty ||
    (!c.deleted && ('${c.author} ${c.text}').toLowerCase().contains(query)) ||
    c.replies.any((r) => commentMatches(r, query));

Widget _empty(String text) =>
    Padding(padding: const EdgeInsets.all(32), child: Text(text, textAlign: TextAlign.center));

class TopPosts extends ConsumerStatefulWidget {
  const TopPosts({super.key});
  @override
  ConsumerState<TopPosts> createState() => _TopState();
}

class _TopState extends ConsumerState<TopPosts> {
  var hours = 24;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final list = topPosts(s.visible.where((p) => !s.mutedPonds.contains(p.pond)), hours);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Top posts', 'أفضل المنشورات'))),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        CupertinoSlidingSegmentedControl<int>(
          groupValue: hours,
          onValueChanged: (v) => setState(() => hours = v!),
          children: {
            24: Text(t(context, 'Today', 'اليوم')),
            168: Text(t(context, 'Week', 'الأسبوع')),
            720: Text(t(context, 'Month', 'الشهر')),
          },
        ),
        if (list.isEmpty) _empty(t(context, 'No posts in this period yet.', 'لا توجد منشورات في هذه الفترة بعد.')),
        for (final p in list.take(30)) PostCard(p, key: ObjectKey(p)),
      ])),
    );
  }
}

/// Posts this person opened, newest first. Kept on this device only.
class ViewHistory extends ConsumerWidget {
  const ViewHistory({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final byId = {for (final p in s.visible) if (p.id != null) p.id!: p};
    final list = [for (final id in s.read.toList().reversed) if (byId[id] != null) byId[id]!];
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(t(context, 'View history', 'سجل المشاهدة')),
        trailing: s.read.isEmpty
            ? null
            : CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => s.change(s.read.clear),
                child: Text(t(context, 'Clear', 'مسح'))),
      ),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        if (list.isEmpty) _empty(t(context, 'Posts you open will show up here.', 'المنشورات التي تفتحها ستظهر هنا.')),
        for (final p in list) PostCard(p, key: ObjectKey(p)),
      ])),
    );
  }
}

/// Hashtags in [posts], most used first. Each post counts a tag once.
List<MapEntry<String, int>> trendingTags(Iterable<Post> posts) {
  final count = <String, int>{};
  for (final p in posts) {
    for (final tag in hashtags(p.text)) {
      count[tag] = (count[tag] ?? 0) + 1;
    }
  }
  return count.entries.toList()..sort((a, b) => b.value != a.value ? b.value - a.value : a.key.compareTo(b.key));
}

Set<String> hashtags(String text) =>
    {for (final m in RegExp(r'(?<![\w/])#([\p{L}\p{N}_]{2,30})', unicode: true).allMatches(text)) m[1]!.toLowerCase()};

/// A list of posts picked by [where], kept up to date with the store.
class PostList extends ConsumerWidget {
  const PostList(this.title, this.where, {super.key});
  final String title;
  final bool Function(Post) where;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final list = s.visible.where((p) => !s.mutedPonds.contains(p.pond) && where(p)).toList();
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(title)),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        if (list.isEmpty) _empty(t(context, 'Nothing here yet.', 'لا يوجد شيء هنا بعد.')),
        for (final p in list) PostCard(p, key: ObjectKey(p)),
      ])),
    );
  }
}

class Explore extends ConsumerWidget {
  const Explore({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final posts = s.visible.where((p) => !s.mutedPonds.contains(p.pond)).toList();
    void open(Widget page) => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => page));
    CupertinoListTile link(String title, Widget page, [String? info]) => CupertinoListTile(
        title: Text(title),
        additionalInfo: info == null ? null : Text(info),
        trailing: const CupertinoListTileChevron(),
        onTap: () => open(page));
    CupertinoListTile filter(String title, bool Function(Post) where) => link(title, PostList(title, where));
    Widget section(String title, List<Widget> rows) =>
        CupertinoListSection.insetGrouped(header: Text(title), children: rows);
    final tags = trendingTags(posts).take(10).toList();
    final flairs = {for (final p in posts) if (p.flair != null && p.flair!.isNotEmpty) p.flair!}.toList()..sort();
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Explore', 'استكشاف'))),
      child: SafeArea(child: ListView(children: [
        section(t(context, 'Discover', 'اكتشف'), [
          link(t(context, 'From your interests', 'من اهتماماتك'), const ForYou()),
          if (online && s.user != null) link(t(context, 'Contests', 'المسابقات'), const Contests()),
          link(t(context, 'Top posts', 'أفضل المنشورات'), const TopPosts()),
          link(t(context, 'View history', 'سجل المشاهدة'), const ViewHistory()),
          if (s.user != null) link(t(context, 'My posts', 'منشوراتي'), const MyPosts()),
          if (online && s.user != null) link(t(context, 'Archive', 'الأرشيف'), const Archive()),
          link(t(context, 'Your interests', 'اهتماماتك'), const Interests()),
          link(t(context, 'Post templates', 'قوالب المنشورات'), const Templates()),
          link(t(context, 'Missions and badges', 'المهام والشارات'), const Achievements()),
          if (posts.isNotEmpty)
            CupertinoListTile(
                title: Text(t(context, 'Surprise me', 'فاجئني')),
                trailing: const Icon(CupertinoIcons.shuffle),
                onTap: () => open(PostPage((posts.toList()..shuffle()).first))),
        ]),
        section(t(context, 'By type', 'حسب النوع'), [
          filter(t(context, 'Photos', 'الصور'), (p) => p.image != null || p.images.isNotEmpty),
          filter(t(context, 'Videos', 'الفيديو'), (p) => p.video != null),
          filter(t(context, 'Polls', 'الاستطلاعات'), (p) => p.poll.isNotEmpty),
          filter(t(context, 'Links', 'الروابط'), (p) => p.link != null && p.link!.isNotEmpty),
        ]),
        if (tags.isNotEmpty)
          section(t(context, 'Trending hashtags', 'هاشتاجات رائجة'), [
            for (final e in tags)
              link('#${e.key}', PostList('#${e.key}', (p) => hashtags(p.text).contains(e.key)), '${e.value}'),
          ]),
        if (flairs.isNotEmpty)
          section(t(context, 'By tag', 'حسب الوسم'), [for (final f in flairs) filter(f, (p) => p.flair == f)]),
        section(t(context, 'Your numbers', 'أرقامك'), [
          for (final e in {
            t(context, 'Ponds joined', 'برك منضم إليها'): s.joined.length,
            t(context, 'People followed', 'أشخاص تتابعهم'): s.following.length,
            t(context, 'Posts opened', 'منشورات فتحتها'): s.read.length,
            t(context, 'Saved posts loaded', 'محفوظات محمّلة'): s.posts.where((p) => p.saved).length,
          }.entries)
            CupertinoListTile(title: Text(e.key), additionalInfo: Text('${e.value}')),
        ]),
      ])),
    );
  }
}

/// Pick several of your own posts and delete them together.
class MyPosts extends ConsumerStatefulWidget {
  const MyPosts({super.key});
  @override
  ConsumerState<MyPosts> createState() => _MyPostsState();
}

class _MyPostsState extends ConsumerState<MyPosts> {
  final picked = <Post>{};
  var busy = false;

  Future<void> remove() async {
    final yes = await showCupertinoDialog<bool>(
        context: context,
        builder: (d) => CupertinoAlertDialog(
              title: Text(t(d, 'Delete ${picked.length} posts?', 'حذف ${picked.length} من المنشورات؟')),
              content: Text(t(d, 'Their comments go with them.', 'ستُحذف تعليقاتها معها.')),
              actions: [
                CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(t(d, 'Cancel', 'إلغاء'))),
                CupertinoDialogAction(
                    isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(t(d, 'Delete', 'حذف'))),
              ],
            ));
    if (yes != true || !mounted) return;
    setState(() => busy = true);
    final s = ref.read(storeProvider);
    // One at a time: a failure stops here and keeps the rest selected.
    await sync(context, () async {
      for (final p in picked.toList()) {
        if (online && p.id != null) await api('posts/${p.id}/delete', {});
        picked.remove(p);
        s.change(() => s.posts.remove(p));
      }
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final mine = s.posts.where((p) => s.user != null && p.author == s.user && p.removed == null).toList();
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(t(context, 'My posts', 'منشوراتي')),
        trailing: picked.isEmpty
            ? null
            : CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: busy ? null : remove,
                child: Text(t(context, 'Delete (${picked.length})', 'حذف (${picked.length})'))),
      ),
      child: SafeArea(child: ListView(children: [
        if (mine.isEmpty) _empty(t(context, 'You have no posts loaded.', 'لا توجد منشورات لك محمّلة.')),
        for (final p in mine)
          CupertinoListTile(
              title: Text(p.text, maxLines: 2),
              subtitle: Text('p/${p.pond}'),
              leading: Icon(picked.contains(p) ? CupertinoIcons.check_mark_circled_solid : CupertinoIcons.circle),
              onTap: busy ? null : () => setState(() => picked.contains(p) ? picked.remove(p) : picked.add(p))),
      ])),
    );
  }
}

/// The person's archived posts: only they can see them, restore them or delete them.
class Archive extends ConsumerStatefulWidget {
  const Archive({super.key});
  @override
  ConsumerState<Archive> createState() => _ArchiveState();
}

class _ArchiveState extends ConsumerState<Archive> {
  List? rows;
  var failed = false, busy = false;

  Future<void> load() async {
    setState(() => failed = false);
    try {
      final r = await api('me/archived') as List;
      if (mounted) setState(() => rows = r);
    } catch (e) {
      debugPrint('$e');
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> act(Map row, String path, Object body) async {
    setState(() => busy = true);
    await sync(context, () async {
      await api('posts/${row['id']}/$path', body);
      if (path == 'archive') await reload(ref.read(storeProvider), keep: true);
      rows?.remove(row);
    });
    if (mounted) setState(() => busy = false);
  }

  Future<void> pick(Map row) async {
    final choice = await showCupertinoModalPopup<String>(
        context: context,
        builder: (c) => CupertinoActionSheet(
              actions: [
                CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, 'restore'), child: Text(t(c, 'Restore', 'استرجاع'))),
                CupertinoActionSheetAction(
                    isDestructiveAction: true,
                    onPressed: () => Navigator.pop(c, 'delete'),
                    child: Text(t(c, 'Delete for good', 'حذف نهائي'))),
              ],
              cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
            ));
    if (!mounted || choice == null) return;
    await act(row, choice == 'restore' ? 'archive' : 'delete', choice == 'restore' ? {'archived': false} : {});
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Archive', 'الأرشيف'))),
        child: SafeArea(child: ListView(children: [
          if (failed)
            CupertinoButton(onPressed: load, child: Text(t(context, "Couldn't load. Try again", 'تعذر التحميل. حاول مرة أخرى')))
          else if (rows == null)
            const Padding(padding: EdgeInsets.all(32), child: CupertinoActivityIndicator())
          else if (rows!.isEmpty)
            _empty(t(context, 'Nothing archived.', 'الأرشيف فاضي.')),
          for (final row in rows ?? const [])
            CupertinoListTile(
                title: Text(row['text'], maxLines: 2),
                subtitle: Text('p/${row['pondId']}'),
                trailing: const Icon(CupertinoIcons.ellipsis),
                onTap: busy ? null : () => pick(row)),
        ])),
      );
}

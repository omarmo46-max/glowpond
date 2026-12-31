import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'extras_pages.dart';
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
          link(t(context, 'Top posts', 'أفضل المنشورات'), const TopPosts()),
          link(t(context, 'View history', 'سجل المشاهدة'), const ViewHistory()),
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

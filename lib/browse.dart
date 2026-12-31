import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

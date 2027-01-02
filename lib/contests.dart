import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'feed.dart';
import 'models.dart';
import 'motion.dart';
import 'theme.dart';

class Contests extends ConsumerStatefulWidget {
  const Contests({super.key});
  @override
  ConsumerState<Contests> createState() => _ContestsState();
}

class _ContestsState extends ConsumerState<Contests> {
  List? contests;
  var failed = false;

  Future<void> load() async {
    await sync(context, () async {
      final r = await api('contests') as List;
      if (mounted) setState(() => contests = r);
    });
    if (mounted) setState(() => failed = contests == null);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }


  /// Opens an entry, so people can read it before voting.
  Future<void> open(String id) => sync(context, () async {
        final post = await fetchPost(ref.read(storeProvider), id);
        if (mounted) {
          await Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(builder: (_) => PostPage(post)));
        }
      });

  Future<void> enter(Map c) async {
    final s = ref.read(storeProvider);
    // The server only takes posts written after the contest began, so only those are offered.
    final since = DateTime.tryParse('${c['since'] ?? ''}');
    final mine = s.visible
        .where((p) => p.author == s.user && p.id != null && !p.shared && (since == null || p.at == null || !p.at!.isBefore(since)))
        .toList();
    if (mine.isEmpty) {
      toast(context, t(context, 'Write a new post first', 'اكتب منشوراً جديداً أولاً'));
      return;
    }
    final id = await showCupertinoModalPopup<String>(
        context: context,
        builder: (m) => CupertinoActionSheet(
              title: Text(t(m, 'Which post?', 'أي منشور؟')),
              actions: [
                for (final p in mine.take(10))
                  CupertinoActionSheetAction(onPressed: () => Navigator.pop(m, p.id), child: Text(p.text, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
              cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(m), child: Text(t(m, 'Cancel', 'إلغاء'))),
            ));
    if (id == null || !mounted) return;
    await sync(context, () async {
      await api('contests/${c['id']}/enter', {'postId': id});
      await load();
      if (mounted) toast(context, t(context, 'You are in!', 'تم الاشتراك!'));
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = contests;
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Contests', 'المسابقات'))),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(12), children: [
        if (failed)
          CupertinoButton(onPressed: load, child: Text(t(context, 'Try again', 'حاول مرة أخرى')))
        else if (list == null)
          const Center(child: CupertinoActivityIndicator())
        else if (list.isEmpty)
          Center(child: Text(t(context, 'No contests yet.', 'لا توجد مسابقات بعد.'))),
        for (final c in list ?? []) ...[
          CupertinoListTile(
              title: Text('🏆 ${c['title']}'),
              subtitle: Text(c['open'] == true
                  ? '${t(context, 'Ends', 'تنتهي')} ${'${c['endsAt']}'.substring(0, 10)}'
                  : t(context, 'Ended', 'انتهت')),
              trailing: c['open'] == true
                  ? CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => enter(c),
                      child: Text(c['entered'] == true ? t(context, 'Change', 'تغيير') : t(context, 'Enter', 'اشترك')))
                  : null),
          for (final (i, e) in (c['entries'] as List).indexed)
            CupertinoListTile(
                leading: Text(i < 3 ? ['🥇', '🥈', '🥉'][i] : '${i + 1}'),
                title: Text('${e['text']}', maxLines: 1),
                subtitle: Text('${e['author']} · p/${e['pond']}'),
                additionalInfo: Text('${e['score']}'),
                onTap: () => open('${e['id']}')),
        ],
      ])),
    );
  }
}

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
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

  Future<void> create() async {
    var title = '', days = '7';
    final ok = await showCupertinoDialog<bool>(
        context: context,
        builder: (d) => CupertinoAlertDialog(
              title: Text(t(d, 'New contest', 'مسابقة جديدة')),
              content: Column(children: [
                CupertinoTextField(placeholder: t(d, 'Title', 'العنوان'), onChanged: (v) => title = v),
                const SizedBox(height: 8),
                CupertinoTextField(placeholder: t(d, 'Days (1 to 60)', 'عدد الأيام (1 إلى 60)'), keyboardType: TextInputType.number, onChanged: (v) => days = v),
              ]),
              actions: [
                CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(t(d, 'Cancel', 'إلغاء'))),
                CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(d, true), child: const Text('OK')),
              ],
            ));
    if (ok != true || !mounted) return;
    await sync(context, () async {
      await api('admin/contests', {'title': title, 'days': int.tryParse(days) ?? 7});
      await load();
    });
  }

  Future<void> enter(Map c) async {
    final s = ref.read(storeProvider);
    final mine = s.visible.where((p) => p.author == s.user && p.id != null && !p.shared).toList();
    if (mine.isEmpty) {
      toast(context, t(context, 'Write a new post first', 'اكتب منشور جديد الأول'));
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
      if (mounted) toast(context, t(context, 'You are in!', 'اشتركت!'));
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = contests;
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Contests', 'المسابقات'))),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(12), children: [
        if (ref.watch(storeProvider).admin)
          CupertinoButton(onPressed: create, child: Text(t(context, 'New contest', 'مسابقة جديدة'))),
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
                      child: Text(c['entered'] == true ? t(context, 'Change', 'غيّر') : t(context, 'Enter', 'اشترك')))
                  : null),
          for (final (i, e) in (c['entries'] as List).indexed)
            CupertinoListTile(
                leading: Text(i < 3 ? ['🥇', '🥈', '🥉'][i] : '${i + 1}'),
                title: Text('${e['text']}', maxLines: 1),
                subtitle: Text('${e['author']} · p/${e['pond']}'),
                additionalInfo: Text('${e['score']}')),
        ],
      ])),
    );
  }
}

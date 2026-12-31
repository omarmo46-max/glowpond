import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'blocked.dart';
import 'bloop.dart';
import 'edit.dart';
import 'feed.dart';
import 'models.dart';
import 'theme.dart';

Future<void> postMenu(BuildContext context, Store s, Post p, {bool full = false}) async {
  final own = s.user != null && s.user == p.author;
  final actions = {
    if (!own) 'spam': t(context, 'Report spam', 'بلاغ: سبام'),
    if (!own) 'abuse': t(context, 'Report abuse', 'بلاغ: إساءة'),
    'copy': t(context, 'Copy text', 'نسخ النص'),
    if (s.user != null) 'cross': t(context, 'Crosspost', 'إعادة نشر في Pond آخر'),
    if (own && p.removed == null) 'edit': t(context, 'Edit post', 'تعديل المنشور'),
    'hide': t(context, 'Hide post', 'إخفاء المنشور'),
    if (!own) 'block': '${t(context, 'Block', 'حظر')} ${p.author}',
    if (own && p.removed == null) 'delete': t(context, 'Delete post', 'حذف المنشور'),
  };
  final pick = await showCupertinoModalPopup<String>(
    context: context,
    builder: (c) => CupertinoActionSheet(
      actions: [
        for (final a in actions.entries)
          CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, a.key), child: Text(a.value))
      ],
      cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
    ),
  );
  if (pick == null) return;
  if (pick == 'copy') {
    await Clipboard.setData(ClipboardData(text: p.text));
    return;
  }
  if (pick == 'cross' || pick == 'edit') {
    if (!context.mounted) return;
    final page = pick == 'cross'
        ? Composer(initialText: '${p.text}\n\n↪ p/${p.pond} · ${p.author}', initialSpans: p.fx)
        : EditText(p.text, p.fx, save: (text, spans) async {
            var ok = !online;
            await sync(context, () async {
              await api('posts/${p.id}/edit', {'text': text, 'effects': spansJson(spans)});
              ok = true;
            });
            if (ok) {
              s.change(() {
                p.text = text;
                p.fx = spans;
                p.edited = true;
              });
            }
            return ok;
          });
    await Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(builder: (_) => page));
    return;
  }
  if (pick == 'delete') {
    if (!context.mounted) return;
    final sure = await showCupertinoDialog<bool>(
        context: context,
        builder: (c) => CupertinoAlertDialog(
              title: Text(t(c, 'Delete this post?', 'حذف هذا المنشور؟')),
              content: Text(t(c, 'Its comments go with it.', 'ستُحذف تعليقاته معه.')),
              actions: [
                CupertinoDialogAction(onPressed: () => Navigator.pop(c, false), child: Text(t(c, 'Cancel', 'إلغاء'))),
                CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(c, true), child: Text(t(c, 'Delete', 'حذف'))),
              ],
            ));
    if (sure != true || !context.mounted) return;
    var ok = !online;
    await sync(context, () async {
      await api('posts/${p.id}/delete', {});
      ok = true;
    });
    if (!ok) return;
    s.change(() => s.posts.remove(p));
    if (full && context.mounted) Navigator.pop(context);
    return;
  }
  if (pick == 'block') {
    if (context.mounted) await setBlocked(context, s, p.author, true);
    return;
  }
  if ((pick == 'spam' || pick == 'abuse') && context.mounted) {
    await sync(context, () => api('posts/${p.id}/report', {'reason': pick}));
  }
  if (pick == 'hide' && online && s.user != null && p.id != null && context.mounted) {
    var ok = false;
    await sync(context, () async {
      await api('posts/${p.id}/hide', {'hidden': true});
      ok = true;
    });
    if (!ok) return;
  }
  s.change(() {
    if (pick == 'hide') {
      s.hidden.add(p);
      if (p.id != null) s.hiddenIds.add(p.id!);
    } else {
      s.reports[p] = pick;
      s.notes.insert(0, 'Report received: p/${p.pond}');
    }
  });
}

class Alerts extends ConsumerWidget {
  const Alerts({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(storeProvider).notes;
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Notifications', 'الإشعارات'))),
      child: SafeArea(child: notes.isEmpty
          ? const Center(child: Bloop(mood: Mood.sleepy))
          : ListView(children: [for (final n in notes) CupertinoListTile(title: Text(n))])),
    );
  }
}

class ModQueue extends ConsumerWidget {
  const ModQueue({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Mod queue (demo)', 'طابور البلاغات (تجريبي)'))),
      child: SafeArea(child: s.reports.isEmpty
          ? const Center(child: Bloop(mood: Mood.happy))
          : ListView(children: [
              for (final r in s.reports.entries.toList())
                CupertinoListSection.insetGrouped(children: [
                  CupertinoListTile(title: Text(r.key.text), subtitle: Text('${r.key.author}: ${r.value}')),
                  CupertinoListTile(
                      title: Text(t(context, 'Remove post', 'إزالة المنشور')),
                      onTap: () => s.change(() {
                            r.key.removed = r.value;
                            s.reports.remove(r.key);
                          })),
                  CupertinoListTile(
                      title: Text(t(context, 'Dismiss', 'تجاهل')),
                      onTap: () => s.change(() => s.reports.remove(r.key))),
                ]),
            ])),
    );
  }
}

class HiddenPosts extends ConsumerStatefulWidget {
  const HiddenPosts({super.key});
  @override
  ConsumerState<HiddenPosts> createState() => _HiddenState();
}

class _HiddenState extends ConsumerState<HiddenPosts> {
  List? remote;
  bool get server => online && ref.read(storeProvider).user != null;

  Future<void> load() => sync(context, () async {
        final r = await api('me/hidden') as List;
        if (mounted) setState(() => remote = r);
      });

  @override
  void initState() {
    super.initState();
    if (server) WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> show(String? id, Post? post) async {
    final s = ref.read(storeProvider);
    var ok = !server || id == null;
    if (!ok) {
      await sync(context, () async {
        await api('posts/$id/hide', {'hidden': false});
        ok = true;
      });
    }
    if (!ok) return;
    s.change(() {
      s.hiddenIds.remove(id);
      s.hidden.removeWhere((p) => p == post || (id != null && p.id == id));
    });
    if (server && mounted) await load();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final rows = server
        ? [for (final p in remote ?? []) (p['id'] as String?, null as Post?, p['text'] as String, 'p/${p['pond']} · ${p['author']}')]
        : [for (final p in s.hidden) (p.id, p as Post?, p.text, 'p/${p.pond} · ${p.author}')];
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Hidden posts', 'المنشورات المخفية'))),
      child: SafeArea(child: server && remote == null
          ? const Center(child: CupertinoActivityIndicator())
          : rows.isEmpty
              ? Center(child: Text(t(context, 'Nothing hidden.', 'لا توجد منشورات مخفية.')))
              : ListView(children: [
                  for (final r in rows)
                    CupertinoListTile(
                        title: Text(r.$3),
                        subtitle: Text(r.$4),
                        trailing: CupertinoButton(
                            onPressed: () => show(r.$1, r.$2), child: Text(t(context, 'Show', 'إظهار')))),
                ])),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'feed.dart';
import 'profile.dart';
import 'models.dart';
import 'package:flutter/cupertino.dart';
import 'smart.dart';
import 'pond_hub.dart';
import 'api.dart';
import 'blocked.dart';
import 'invites.dart';
import 'weekly.dart';
import 'theme.dart';

export 'avatar.dart';

class Inbox extends StatefulWidget {
  const Inbox({super.key});
  @override
  State<Inbox> createState() => _InboxState();
}

class _InboxState extends State<Inbox> {
  List notices = [], scheduled = [];
  var muted = <String>{};
  int? quietFrom, quietTo; // UTC minutes
  final keywords = TextEditingController();
  var keywordsSaved = false;
  var loaded = false;

  @override
  void dispose() {
    keywords.dispose();
    super.dispose();
  }

  static String clock(int utc) {
    final local = (utc + DateTime.now().timeZoneOffset.inMinutes) % 1440;
    return '${(local ~/ 60).toString().padLeft(2, '0')}:${(local % 60).toString().padLeft(2, '0')}';
  }

  Future<int?> pickTime(String title, int initial) async {
    var chosen = DateTime(2026, 1, 1, initial ~/ 60, initial % 60);
    final ok = await showCupertinoModalPopup<bool>(
        context: context,
        builder: (c) => Container(
              height: 300,
              color: CupertinoTheme.of(c).scaffoldBackgroundColor,
              child: SafeArea(top: false, child: Column(children: [
                CupertinoButton(onPressed: () => Navigator.pop(c, true), child: Text('$title ✓')),
                Expanded(child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.time,
                    use24hFormat: true,
                    initialDateTime: chosen,
                    onDateTimeChanged: (d) => chosen = d)),
              ])),
            ));
    if (ok != true) return null;
    return (chosen.hour * 60 + chosen.minute - DateTime.now().timeZoneOffset.inMinutes) % 1440;
  }

  Future<void> setQuiet(int? from, int? to) => sync(context, () async {
        await api('me/quiet-hours', {'from': from, 'to': to});
        if (mounted) {
          setState(() {
            quietFrom = from;
            quietTo = to;
          });
        }
      });

  Future<void> chooseQuiet() async {
    final from = await pickTime(t(context, 'Quiet from', 'الهدوء من'), 22 * 60);
    if (from == null || !mounted) return;
    final to = await pickTime(t(context, 'Quiet until', 'الهدوء حتى'), 8 * 60);
    if (to == null || !mounted || from == to) return;
    await setQuiet(from, to);
  }

  Future<void> openPost(String id) => sync(context, () async {
        final store = ProviderScope.containerOf(context, listen: false).read(storeProvider);
        final post = await fetchPost(store, id);
        if (mounted) await Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => PostPage(post)));
      });

  Future<void> load() => sync(context, () async {
        final n = await api('me/notices');
        final p = await api('me/scheduled') as List;
        if (!mounted) return;
        final first = !loaded;
        setState(() {
          loaded = true;
          notices = n['items'];
          muted = Set<String>.from(n['muted']);
          scheduled = p;
          quietFrom = n['quietFrom'];
          quietTo = n['quietTo'];
          // A reload after cancelling a post must not wipe words still being typed.
          if (first) keywords.text = List<String>.from(n['keywords'] ?? []).join('، ');
        });
      });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  @override
  Widget build(BuildContext context) {
    final kinds = {'mod': t(context, 'Moderator replies', 'ردود المشرفين'), 'reply': t(context, 'Replies', 'الردود'), 'award': t(context, 'Awards', 'الجوائز'), 'mention': t(context, 'Mentions', 'الإشارات إليك'), 'follow': t(context, 'Followed posts', 'منشورات تتابعها'), 'keyword': t(context, 'Keywords', 'الكلمات المفتاحية'), 'post': t(context, 'New posts', 'منشورات جديدة'), 'gift': t(context, 'Gifts', 'الهدايا'), 'week': t(context, 'Weekly summary', 'الملخص الأسبوعي'), 'invite': t(context, 'Invites', 'الدعوات'), 'convinced': t(context, 'Your reply convinced someone', 'ردك أقنع أحدهم'), 'outcome': t(context, 'Updates on posts you replied to', 'تحديثات منشورات رددت عليها')};
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Inbox', 'الوارد'))),
      child: SafeArea(child: ListView(children: [
        CupertinoListTile(
            title: Text(t(context, 'Invites', 'الدعوات')),
            trailing: const CupertinoListTileChevron(),
            onTap: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => const CoauthorInvites()))),
        // What arrived comes first; the settings follow.
        if (loaded && notices.isEmpty && scheduled.isEmpty)
          Padding(
              padding: const EdgeInsets.all(24),
              child: Text(t(context, 'No notifications yet.', 'لا توجد إشعارات بعد.'), textAlign: TextAlign.center)),
        for (final (postId, kind, actors) in groupByPost(notices))
          CupertinoListTile(
              title: Text('${kinds[kind] ?? kind} (${actors.length})'),
              // The weekly summary is about you, so it names nobody.
              subtitle: Text(kind == 'week' ? t(context, 'Your week is ready. Tap to see it.', 'ملخص أسبوعك جاهز. اضغط لعرضه.') : actorsLine(actors)),
              trailing: kind == 'invite' || kind == 'week' || postId != null ? const CupertinoListTileChevron() : null,
              onTap: kind == 'invite' || kind == 'week'
                  ? () => Navigator.of(context).push(CupertinoPageRoute<void>(
                      builder: (_) => kind == 'invite' ? const CoauthorInvites() : const WeekPage()))
                  : postId != null
                      ? () => openPost(postId)
                      // A new follower has no post: their page is the place to go.
                      : actors.length == 1
                          ? () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => UserPage(actors.first)))
                          : null),
        if (scheduled.isNotEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(t(context, 'Scheduled', 'المجدولة'))),
        for (final p in scheduled)
          CupertinoListTile(
              title: Text(p['text']),
              subtitle: Text('p/${p['pondId']} · ${DateTime.parse(p['createdAt']).toLocal().toString().substring(0, 16)}'),
              trailing: CupertinoButton(
                  child: Text(t(context, 'Cancel', 'إلغاء')),
                  onPressed: () async {
                    if (!await sure(context, t(context, 'Cancel this scheduled post?', 'هل تريد إلغاء المنشور المجدول؟'), t(context, 'Delete it', 'احذفه'))) return;
                    if (!context.mounted) return;
                    await sync(context, () async {
                      await api('me/scheduled/${p['id']}/cancel', {});
                      await load();
                    });
                  })),
        Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 24, 16, 4),
            child: Text(t(context, 'Notification settings', 'إعدادات الإشعارات'), style: const TextStyle(fontWeight: FontWeight.w700))),
        CupertinoButton(
            onPressed: () => pauseNotices(context), child: Text(t(context, 'Pause notifications', 'إيقاف الإشعارات مؤقتاً'))),
        CupertinoListTile(
            title: Text(t(context, 'Daily quiet hours', 'ساعات الهدوء اليومية')),
            subtitle: Text(quietFrom == null ? t(context, 'Off', 'متوقفة') : '${clock(quietFrom!)} → ${clock(quietTo!)}'),
            trailing: quietFrom == null
                ? const CupertinoListTileChevron()
                : CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => setQuiet(null, null),
                    child: Text(t(context, 'Turn off', 'إيقاف'))),
            onTap: chooseQuiet),
        Padding(
            padding: const EdgeInsets.all(16),
            child: CupertinoTextField(
                controller: keywords,
                onChanged: (_) => setState(() => keywordsSaved = false),
                placeholder: t(context, 'Tell me about these words (comma between)', 'نبّهني عند ورود هذه الكلمات (افصل بينها بفاصلة)'))),
        CupertinoButton(
            onPressed: () => sync(context, () async {
                  final list = keywords.text.split(RegExp('[,،]')).map((w) => w.trim()).where((w) => w.isNotEmpty).toList();
                  await api('me/keywords', {'keywords': list});
                  if (mounted) setState(() => keywordsSaved = true);
                }),
            child: Text(keywordsSaved ? t(context, 'Saved ✓', 'تم الحفظ ✓') : t(context, 'Save keywords', 'حفظ الكلمات'))),
        for (final k in kinds.entries)
          CupertinoListTile(
              title: Text(k.value),
              trailing: CupertinoSwitch(
                  value: !muted.contains(k.key),
                  onChanged: (on) async {
                    setState(() => on ? muted.remove(k.key) : muted.add(k.key));
                    var ok = false;
                    await sync(context, () async {
                      await api('me/muted', {'muted': muted.toList()});
                      ok = true;
                    });
                    // The switch goes back when the server did not keep the change.
                    if (!ok && mounted) setState(() => on ? muted.add(k.key) : muted.remove(k.key));
                  })),
      ])),
    );
  }
}

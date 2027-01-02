import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'motion.dart';
import 'ponds.dart';
import 'theme.dart';

/// With a pond: its moderator tools. Without: your removed posts and appeals.
class Moderation extends StatefulWidget {
  const Moderation({super.key, this.pond});
  final String? pond;
  @override
  State<Moderation> createState() => _ModerationState();
}

class _ModerationState extends State<Moderation> {
  dynamic data;

  Future<void> load() => sync(context, () async {
        final r = await api(widget.pond == null ? 'me/removed' : 'ponds/${widget.pond}/mod');
        if (mounted) setState(() => data = r);
      });

  Future<void> act(String path, Object body) => sync(context, () async {
        await api(path, body);
        await load();
      });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Widget section(String title, List<Widget> rows) => CupertinoListSection.insetGrouped(
      header: Text(title),
      children: rows.isEmpty ? [CupertinoListTile(title: Text(t(context, 'Nothing here.', 'لا يوجد شيء.')))] : rows);

  List<Widget> mine() => [
        section(t(context, 'Removed posts', 'المنشورات المزالة'), [
          for (final p in data)
            CupertinoListTile(
                title: Text(p['text']),
                subtitle: Text('p/${p['pond']} · ${p['reason']}${p['status'] == null ? '' : ' · ${p['status']}'}'),
                trailing: p['canAppeal']
                    ? CupertinoButton(
                        child: Text(t(context, 'Appeal', 'استئناف')),
                        onPressed: () async {
                          final why = await ask(context, t(context, 'Why should it come back?', 'لماذا يجب أن يعود؟'));
                          if (why == null || !context.mounted) return;
                          if (why.trim().length < 3) {
                            toast(context, t(context, 'Write a little more', 'اكتب أكثر قليلاً'));
                            return;
                          }
                          await act('posts/${p['id']}/appeal', {'text': why});
                        })
                    : null),
        ]),
      ];

  List<Widget> tools() => [
        section('AutoMod', [
          CupertinoListTile(
              title: Text(t(context, 'Blocked words', 'الكلمات الممنوعة')),
              subtitle: Text((data['words'] as List).join(', ')),
              trailing: const CupertinoListTileChevron(),
              onTap: () async {
                final text = await ask(context, t(context, 'Separate with commas', 'افصل بينها بفاصلة'),
                    (data['words'] as List).join(', '));
                if (text == null || !mounted) return;
                await act('ponds/${widget.pond}/automod', {'words': text.split(RegExp('[,،\n]'))});
              }),
        ]),
        section(t(context, 'Appeals', 'الاستئنافات'), [
          for (final a in data['appeals']) ...[
            CupertinoListTile(title: Text(a['post']), subtitle: Text('${a['reason']} → ${a['text']}')),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              CupertinoButton(
                  onPressed: () => act('appeals/${a['id']}', {'accept': true}),
                  child: Text(t(context, 'Restore', 'استعادة'))),
              CupertinoButton(
                  onPressed: () => act('appeals/${a['id']}', {'accept': false}),
                  child: Text(t(context, 'Reject', 'رفض'))),
            ]),
          ],
        ]),
        section(t(context, 'Mod log', 'سجل الإشراف'), [
          for (final l in data['log'])
            CupertinoListTile(
                title: Text(l['reason']),
                subtitle: Text('${l['mod']} · ${DateTime.parse(l['at']).toLocal().toString().substring(0, 16)}')),
        ]),
      ];

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(
            middle: Text(widget.pond == null ? t(context, 'Appeals', 'الاستئناف') : 'p/${widget.pond}')),
        child: SafeArea(
            child: data == null
                // Tapping tries again when the first load failed.
                ? Center(child: CupertinoButton(onPressed: load, child: const CupertinoActivityIndicator()))
                : ListView(children: widget.pond == null ? mine() : tools())),
      );
}

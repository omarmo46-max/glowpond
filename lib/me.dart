import 'package:flutter/cupertino.dart';
import 'smart.dart';
import 'pond_hub.dart';
import 'api.dart';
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

  Future<void> load() => sync(context, () async {
        final n = await api('me/notices');
        final p = await api('me/scheduled') as List;
        if (!mounted) return;
        setState(() {
          notices = n['items'];
          muted = Set<String>.from(n['muted']);
          scheduled = p;
        });
      });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  @override
  Widget build(BuildContext context) {
    final kinds = {'reply': t(context, 'Replies', 'الردود'), 'award': t(context, 'Awards', 'الجوائز'), 'mention': t(context, 'Mentions', 'الإشارات إليك'), 'follow': t(context, 'Followed posts', 'منشورات تتابعها')};
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Inbox', 'الوارد'))),
      child: SafeArea(child: ListView(children: [
        CupertinoButton(
            onPressed: () => pauseNotices(context), child: Text(t(context, 'Pause notifications', 'إيقاف الإشعارات مؤقتاً'))),
        for (final k in kinds.entries)
          CupertinoListTile(
              title: Text(k.value),
              trailing: CupertinoSwitch(
                  value: !muted.contains(k.key),
                  onChanged: (on) {
                    setState(() => on ? muted.remove(k.key) : muted.add(k.key));
                    sync(context, () => api('me/muted', {'muted': muted.toList()}));
                  })),
        for (final (kind, actors) in groupNotices(notices))
          CupertinoListTile(
              title: Text('${kinds[kind] ?? kind} (${actors.length})'), subtitle: Text(actorsLine(actors))),
        if (scheduled.isNotEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(t(context, 'Scheduled', 'المجدولة'))),
        for (final p in scheduled)
          CupertinoListTile(
              title: Text(p['text']),
              subtitle: Text('p/${p['pondId']} · ${DateTime.parse(p['createdAt']).toLocal().toString().substring(0, 16)}'),
              trailing: CupertinoButton(
                  child: Text(t(context, 'Cancel', 'إلغاء')),
                  onPressed: () => sync(context, () async {
                        await api('me/scheduled/${p['id']}/cancel', {});
                        await load();
                      }))),
      ])),
    );
  }
}

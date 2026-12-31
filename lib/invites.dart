import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'theme.dart';

/// Invites to private ponds and to co-author posts.
class CoauthorInvites extends StatefulWidget {
  const CoauthorInvites({super.key});
  @override
  State<CoauthorInvites> createState() => _InvitesState();
}

class _InvitesState extends State<CoauthorInvites> {
  List? items;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> load() async {
    await sync(context, () async {
      final posts = await api('me/coauthor-invites') as List;
      final ponds = await api('me/pond-invites') as List;
      if (mounted) setState(() => items = [...ponds, ...posts]);
    });
    // After a failed first load, show the empty page instead of spinning.
    if (mounted && items == null) setState(() => items = []);
  }

  Future<void> answer(String id, bool accept) => sync(context, () async {
        await api(id.startsWith('pond:') ? 'me/pond-invites/${id.substring(5)}' : 'posts/$id/coauthor/answer', {'accept': accept});
        await load();
      });

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Invites', 'الدعوات'))),
        child: SafeArea(
            child: items == null
                ? const Center(child: CupertinoActivityIndicator())
                : items!.isEmpty
                    ? Center(child: Text(t(context, 'No invites.', 'لا توجد دعوات.')))
                    : ListView(children: [
                        for (final p in items!)
                          CupertinoListTile(
                              title: p['id'] == null ? Text('p/${p['pond']}') : Text('${p['text']}', maxLines: 2),
                              subtitle: Text(p['id'] == null
                                  ? t(context, 'Invitation to join a pond', 'دعوة للانضمام إلى بركة')
                                  : '${p['author']} · p/${p['pond']}'),
                              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                for (final yes in [true, false])
                                  CupertinoButton(
                                      padding: const EdgeInsets.all(10),
                                      onPressed: () => answer(p['id'] ?? 'pond:${p['pond']}', yes),
                                      child: Icon(yes ? CupertinoIcons.check_mark_circled : CupertinoIcons.xmark_circle,
                                          semanticLabel: yes ? t(context, 'Accept', 'قبول') : t(context, 'Decline', 'رفض'))),
                              ])),
                      ])),
      );
}

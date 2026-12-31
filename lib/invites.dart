import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'theme.dart';

/// Posts that other people asked you to co-author.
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
      final r = await api('me/coauthor-invites') as List;
      if (mounted) setState(() => items = r);
    });
    // After a failed first load, show the empty page instead of spinning.
    if (mounted && items == null) setState(() => items = []);
  }

  Future<void> answer(String id, bool accept) => sync(context, () async {
        await api('posts/$id/coauthor/answer', {'accept': accept});
        await load();
      });

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Co-author invites', 'دعوات المشاركة في الكتابة'))),
        child: SafeArea(
            child: items == null
                ? const Center(child: CupertinoActivityIndicator())
                : items!.isEmpty
                    ? Center(child: Text(t(context, 'No invites.', 'لا توجد دعوات.')))
                    : ListView(children: [
                        for (final p in items!)
                          CupertinoListTile(
                              title: Text('${p['text']}', maxLines: 2),
                              subtitle: Text('${p['author']} · p/${p['pond']}'),
                              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                for (final yes in [true, false])
                                  CupertinoButton(
                                      padding: const EdgeInsets.all(10),
                                      onPressed: () => answer(p['id'], yes),
                                      child: Icon(yes ? CupertinoIcons.check_mark_circled : CupertinoIcons.xmark_circle,
                                          semanticLabel: yes ? t(context, 'Accept', 'قبول') : t(context, 'Decline', 'رفض'))),
                              ])),
                      ])),
      );
}

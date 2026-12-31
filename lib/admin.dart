import 'package:flutter/cupertino.dart';
import 'api.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  List items = [];
  Future<void> load() => sync(context, () async {
        final r = await api('admin/reports') as List;
        if (mounted) setState(() => items = r);
      });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> resolve(Map i, bool remove) => sync(context, () async {
        await api('admin/resolve', {'type': i['type'], 'id': i['id'], 'remove': remove});
        await load();
      });

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: const CupertinoNavigationBar(middle: Text('Admin')),
        child: SafeArea(child: ListView(children: [
          for (final i in items)
            CupertinoListSection.insetGrouped(children: [
              CupertinoListTile(title: Text(i['text']), subtitle: Text('${i['type']}: ${i['reason']}')),
              CupertinoListTile(title: const Text('Remove'), onTap: () => resolve(i, true)),
              CupertinoListTile(title: const Text('Dismiss'), onTap: () => resolve(i, false)),
            ]),
        ])),
      );
}

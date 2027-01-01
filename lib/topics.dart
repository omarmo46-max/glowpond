import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'chat.dart';
import 'theme.dart';

/// Separate threads inside one group.
class Topics extends StatefulWidget {
  const Topics(this.group, this.name, {super.key});
  final String group, name;
  @override
  State<Topics> createState() => _TopicsState();
}

class _TopicsState extends State<Topics> {
  List? topics;
  final title = TextEditingController();

  Future<void> load() => sync(context, () async {
        final r = await api('groups/${widget.group}/topics') as List;
        if (mounted) setState(() => topics = r);
      });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(widget.name)),
        child: SafeArea(child: ListView(children: [
          Padding(
              padding: const EdgeInsets.all(12),
              child: CupertinoTextField(
                  controller: title,
                  maxLength: 60,
                  placeholder: t(context, 'New topic, then press enter', 'موضوع جديد، وبعدين إدخال'),
                  onSubmitted: (v) => sync(context, () async {
                        if (v.trim().isEmpty) return;
                        await api('groups/${widget.group}/topics', {'title': v.trim()});
                        title.clear();
                        await load();
                      }))),
          if (topics == null)
            Center(child: CupertinoButton(onPressed: load, child: const CupertinoActivityIndicator()))
          else if (topics!.isEmpty)
            Center(child: Text(t(context, 'No topics yet.', 'لا توجد مواضيع بعد.'))),
          for (final x in topics ?? [])
            CupertinoListTile(
                title: Text('# ${x['title']}'),
                trailing: const CupertinoListTileChevron(),
                onTap: () => Navigator.of(context)
                    .push(CupertinoPageRoute<void>(builder: (_) => Room('topic:${x['id']}', x['title'], null)))),
        ])),
      );
}

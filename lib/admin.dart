import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'theme.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  var tab = 'reports', query = '';
  dynamic data;

  static const paths = {'reports': 'admin/reports', 'stats': 'admin/stats', 'users': 'admin/users', 'ponds': 'admin/ponds', 'errors': 'admin/errors'};

  Future<void> load() => sync(context, () async {
        final asked = tab;
        final path = asked == 'users' ? 'admin/users?q=${Uri.encodeQueryComponent(query)}' : paths[asked]!;
        final r = await api(path);
        // A slow answer for a tab that is no longer open is ignored.
        if (mounted && asked == tab) setState(() => data = r);
      });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> act(String path, Map body) => sync(context, () async {
        await api(path, body);
        await load();
      });

  Future<void> confirm(String title, String path, Map body) async {
    final yes = await showCupertinoDialog<bool>(
        context: context,
        builder: (d) => CupertinoAlertDialog(title: Text(title), actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(t(d, 'Cancel', 'إلغاء'))),
              CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(t(d, 'Yes', 'نعم'))),
            ]));
    if (yes == true && mounted) await act(path, body);
  }

  Widget group(List<Widget> rows) => CupertinoListSection.insetGrouped(children: rows);
  Widget button(String label, VoidCallback f) => CupertinoButton(padding: EdgeInsets.zero, onPressed: f, child: Text(label));

  List<Widget> rows(BuildContext context) {
    final d = data;
    if (d == null) return [const Padding(padding: EdgeInsets.all(32), child: CupertinoActivityIndicator())];
    final empty = [Padding(padding: const EdgeInsets.all(32), child: Text(t(context, 'Nothing here.', 'لا يوجد شيء.'), textAlign: TextAlign.center))];
    if (tab == 'stats') {
      final names = {
        'users': t(context, 'Accounts', 'الحسابات'),
        'newUsers': t(context, 'New this week', 'جدد هذا الأسبوع'),
        'activeUsers': t(context, 'Active this week', 'نشطون هذا الأسبوع'),
        'posts': t(context, 'Posts', 'المنشورات'),
        'comments': t(context, 'Comments', 'التعليقات'),
        'ponds': t(context, 'Ponds', 'البرك'),
      };
      return [group([for (final e in names.entries) CupertinoListTile(title: Text(e.value), additionalInfo: Text('${d[e.key]}'))])];
    }
    final list = d as List;
    if (list.isEmpty) return empty;
    return [
      for (final i in list)
        group(switch (tab) {
          'users' => [
              CupertinoListTile(
                  title: Text(i['username']),
                  subtitle: i['suspended'] ? Text(t(context, 'Suspended', 'موقوف')) : null,
                  trailing: button(
                      i['suspended'] ? t(context, 'Restore', 'إعادة') : t(context, 'Suspend', 'إيقاف'),
                      () => confirm('${i['username']}?', 'admin/suspend', {'id': i['id'], 'suspended': !i['suspended']}))),
            ],
          'ponds' => [
              CupertinoListTile(
                  title: Text('p/${i['name']}'),
                  subtitle: Text('${i['members']} ${t(context, 'members', 'عضو')}'),
                  trailing: button(
                      i['closed'] ? t(context, 'Reopen', 'فتح') : t(context, 'Close', 'إغلاق'),
                      () => confirm('p/${i['name']}?', 'admin/pond', {'name': i['name'], 'closed': !i['closed']}))),
            ],
          'errors' => [
              CupertinoListTile(title: Text(i['message'], maxLines: 3), subtitle: Text('${i['platform']} · ${i['createdAt']}')),
              Padding(padding: const EdgeInsets.all(12), child: Text(i['stack'], maxLines: 8, style: const TextStyle(fontSize: 11))),
            ],
          _ => [
              CupertinoListTile(title: Text(i['text'], maxLines: 4), subtitle: Text('${i['type']}: ${i['reason']}')),
              CupertinoListTile(title: Text(t(context, 'Remove', 'حذف')), onTap: () => confirm(t(context, 'Remove this?', 'حذف هذا؟'), 'admin/resolve', {'type': i['type'], 'id': i['id'], 'remove': true})),
              CupertinoListTile(title: Text(t(context, 'Dismiss', 'تجاهل البلاغ')), onTap: () => act('admin/resolve', {'type': i['type'], 'id': i['id'], 'remove': false})),
            ],
        }),
    ];
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Admin', 'الإدارة'))),
        child: SafeArea(child: ListView(children: [
          Padding(
              padding: const EdgeInsets.all(8),
              child: CupertinoSlidingSegmentedControl<String>(
                groupValue: tab,
                onValueChanged: (v) {
                  setState(() {
                    tab = v!;
                    data = null;
                  });
                  load();
                },
                children: {
                  'reports': Text(t(context, 'Reports', 'بلاغات')),
                  'stats': Text(t(context, 'Stats', 'أرقام')),
                  'users': Text(t(context, 'Users', 'أعضاء')),
                  'ponds': Text(t(context, 'Ponds', 'برك')),
                  'errors': Text(t(context, 'Errors', 'أعطال')),
                },
              )),
          if (tab == 'users')
            Padding(
                padding: const EdgeInsets.all(8),
                child: CupertinoSearchTextField(onSubmitted: (v) {
                  query = v.trim();
                  load();
                })),
          ...rows(context),
        ])),
      );
}

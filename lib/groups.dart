import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'blocked.dart';
import 'motion.dart';
import 'theme.dart';
import 'topics.dart';

Future<String?> _prompt(BuildContext context, String title) {
  var value = '';
  return showCupertinoDialog<String>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
            title: Text(title),
            content: CupertinoTextField(autofocus: true, onChanged: (v) => value = v),
            actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(d), child: Text(t(d, 'Cancel', 'إلغاء'))),
              CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(d, value.trim()), child: const Text('OK')),
            ],
          ));
}

/// The groups section of the chat list.
class Groups extends StatefulWidget {
  const Groups({super.key, required this.open});
  final void Function(String room, String title) open;
  @override
  State<Groups> createState() => _GroupsState();
}

class _GroupsState extends State<Groups> {
  List groups = [];

  Future<void> load() => sync(context, () async {
        final r = await api('groups') as List;
        if (mounted) setState(() => groups = r);
      });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> create() async {
    final name = await _prompt(context, t(context, 'Group name', 'اسم المجموعة'));
    if (name == null || name.isEmpty || !mounted) return;
    final people = await _prompt(context, t(context, 'Usernames, separated by spaces', 'أسماء المستخدمين، بينها مسافة'));
    if (people == null || people.isEmpty || !mounted) return;
    await sync(context, () async {
      await api('groups', {'name': name, 'members': people.split(RegExp(r'[\s,،]+')).where((x) => x.isNotEmpty).toList()});
      await load();
    });
  }

  Future<void> options(Map g) async {
    final pick = await showCupertinoModalPopup<String>(
        context: context,
        builder: (c) => CupertinoActionSheet(
              title: Text((g['members'] as List).join(' · ')),
              actions: [
                CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, 'topics'), child: Text(t(c, 'Topics', 'المواضيع'))),
                CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, 'rename'), child: Text(t(c, 'Rename group', 'تغيير اسم المجموعة'))),
                CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, 'add'), child: Text(t(c, 'Add someone', 'أضف شخصاً'))),
                CupertinoActionSheetAction(
                    isDestructiveAction: true, onPressed: () => Navigator.pop(c, 'leave'), child: Text(t(c, 'Leave group', 'مغادرة المجموعة'))),
              ],
              cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
            ));
    if (pick == null || !mounted) return;
    if (pick == 'topics') {
      await Navigator.of(context, rootNavigator: true)
          .push(CupertinoPageRoute<void>(builder: (_) => Topics('${g['id']}', '${g['name']}')));
      return;
    }
    if (pick == 'leave' &&
        (!await sure(context, t(context, 'Leave ${g['name']}?', 'تغادر ${g['name']}؟'), t(context, 'Leave', 'مغادرة')) || !mounted)) {
      return;
    }
    if (pick == 'rename') {
      final name = await _prompt(context, t(context, 'Group name', 'اسم المجموعة'));
      if (name == null || name.isEmpty || !mounted) return;
      await sync(context, () async {
        await api('groups/${g['id']}/rename', {'name': name});
        await load();
      });
      return;
    }
    String? who;
    if (pick == 'add') {
      who = await _prompt(context, t(context, 'Username', 'اسم المستخدم'));
      if (who == null || who.isEmpty || !mounted) return;
    }
    await sync(context, () async {
      await api('groups/${g['id']}/$pick', who == null ? {} : {'username': who});
      await load();
      if (who != null && mounted) toast(context, t(context, 'Added', 'تمت الإضافة'));
    });
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        CupertinoListTile(
            leading: const Icon(CupertinoIcons.person_3_fill),
            title: Text(t(context, 'New group', 'مجموعة جديدة')),
            onTap: create),
        for (final g in groups)
          CupertinoListTile(
              title: Text('${g['name']}'),
              subtitle: Text('${(g['members'] as List).length} ${t(context, 'members', 'أعضاء')}'),
              trailing: CupertinoButton(
                  padding: const EdgeInsets.all(8),
                  onPressed: () => options(g),
                  child: Icon(CupertinoIcons.ellipsis, semanticLabel: t(context, 'Group options', 'خيارات المجموعة'))),
              onTap: () => widget.open('group:${g['id']}', '${g['name']}')),
      ]);
}

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'models.dart';
import 'theme.dart';
import 'words.dart';

/// Blocks or unblocks, on the server too. Undone locally if the server says no.
Future<void> setBlocked(BuildContext context, Store s, String name, bool on) async {
  s.change(() => on ? s.blocked.add(name) : s.blocked.remove(name));
  var ok = !online || s.user == null;
  if (ok) return;
  await sync(context, () async {
    await api('users/$name/block', {'blocked': on});
    ok = true;
  });
  if (!ok) s.change(() => on ? s.blocked.remove(name) : s.blocked.add(name));
}

/// A yes/no question before something that is hard to take back.
Future<bool> sure(BuildContext context, String title, String action, [String? message]) async =>
    await showCupertinoDialog<bool>(
        context: context,
        builder: (d) => CupertinoAlertDialog(title: Text(title), content: message == null ? null : Text(message), actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(t(d, 'Cancel', 'إلغاء'))),
              CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(action)),
            ])) ==
    true;

/// Everything this person has blocked or muted, each undone from here.
class BlockedUsers extends ConsumerWidget {
  const BlockedUsers({super.key});

  Future<void> confirmUnblock(BuildContext context, Store s, String name) async {
    final yes = await showCupertinoDialog<bool>(
        context: context,
        builder: (d) => CupertinoAlertDialog(
              title: Text(t(d, 'Unblock $name?', 'فك حظر $name؟')),
              content: Text(t(d, 'Their posts and comments will show again.', 'ستظهر منشوراته وتعليقاته من جديد.')),
              actions: [
                CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(t(d, 'Cancel', 'إلغاء'))),
                CupertinoDialogAction(onPressed: () => Navigator.pop(d, true), child: Text(t(d, 'Unblock', 'فك الحظر'))),
              ],
            ));
    if (yes == true && context.mounted) await setBlocked(context, s, name, false);
  }

  Widget section(String title, String empty, List<Widget> rows) => CupertinoListSection.insetGrouped(
      header: Text('$title (${rows.length})'),
      children: rows.isEmpty ? [CupertinoListTile(title: Text(empty, maxLines: 2))] : rows);

  Widget undo(String label, VoidCallback onPressed) =>
      CupertinoButton(padding: EdgeInsets.zero, onPressed: onPressed, child: Text(label));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Blocked and muted', 'المحظورون والمكتومون'))),
      child: SafeArea(child: ListView(children: [
        section(t(context, 'Blocked accounts', 'حسابات محظورة'), t(context, 'No blocked accounts', 'لا توجد حسابات محظورة'), [
          for (final name in s.blocked.toList()..sort())
            CupertinoListTile(
                title: Text(name),
                trailing: undo(t(context, 'Unblock', 'فك الحظر'), () => confirmUnblock(context, s, name))),
        ]),
        section(t(context, 'Muted ponds', 'برك مكتومة'), t(context, 'No muted ponds', 'لا توجد برك مكتومة'), [
          for (final pond in s.mutedPonds.toList()..sort())
            CupertinoListTile(
                title: Text('p/$pond'),
                trailing: undo(t(context, 'Unmute', 'إلغاء الكتم'), () => s.change(() => s.mutedPonds.remove(pond)))),
        ]),
        section(t(context, 'Muted words', 'كلمات مكتومة'), t(context, 'No muted words', 'لا توجد كلمات مكتومة'), [
          for (final word in s.muted.toList()..sort())
            CupertinoListTile(
                title: Text(word),
                trailing: undo(t(context, 'Unmute', 'إلغاء الكتم'), () => s.change(() => s.muted.remove(word)))),
        ]),
        CupertinoButton(
            onPressed: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => const MutedWords())),
            child: Text(t(context, 'Add a word or mute a pond', 'أضف كلمة أو اكتم بركة'))),
      ])),
    );
  }
}

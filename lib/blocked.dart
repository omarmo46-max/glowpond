import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'models.dart';
import 'theme.dart';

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

class BlockedUsers extends ConsumerWidget {
  const BlockedUsers({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Blocked users', 'المحظورون'))),
      child: SafeArea(child: s.blocked.isEmpty
          ? Center(child: Text(t(context, "You haven't blocked anyone.", 'لم تحظر أحداً.')))
          : ListView(children: [
              for (final name in s.blocked.toList())
                CupertinoListTile(
                    title: Text(name),
                    trailing: CupertinoButton(
                        onPressed: () => setBlocked(context, s, name, false),
                        child: Text(t(context, 'Unblock', 'فك الحظر')))),
            ])),
    );
  }
}

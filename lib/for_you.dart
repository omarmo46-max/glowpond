import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'feed.dart';
import 'models.dart';
import 'theme.dart';

/// Fresh picks from the ponds you joined: not yours, not voted on yet.
class ForYou extends ConsumerWidget {
  const ForYou({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final list = s.visible
        .where((p) => s.joined.contains(p.pond) && !s.mutedPonds.contains(p.pond) && p.author != s.user && p.vote == 0)
        .toList()
      ..sort((a, b) => b.hot.compareTo(a.hot));
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'From your interests', 'من اهتماماتك'))),
      child: SafeArea(child: list.isEmpty
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(
              t(context, 'Join more ponds to see picks here.', 'انضم إلى مزيد من البرك لتظهر لك اقتراحات.'), textAlign: TextAlign.center)))
          : ListView(padding: const EdgeInsets.all(16), children: [
              for (final p in list.take(30)) PostCard(p, key: ObjectKey(p)),
            ])),
    );
  }
}

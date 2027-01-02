import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'models.dart';
import 'motion.dart';
import 'ponds.dart';
import 'theme.dart';

/// Kept while the app runs, so scrolling the feed does not ask again.
final suggestedPonds = FutureProvider<List>((ref) async {
  final user = ref.watch(storeProvider.select((s) => s.user));
  if (!online || user == null) return const [];
  return await api('ponds/suggested') as List;
});

/// A sideways row of ponds to join, shown inside the home feed.
class SuggestedPonds extends ConsumerWidget {
  const SuggestedPonds({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final list = [
      for (final p in ref.watch(suggestedPonds).valueOrNull ?? const [])
        if (!s.flags.contains('nosuggest:${p['name']}') && !s.mutedPonds.contains(p['name'])) p as Map
    ];
    if (list.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t(context, 'Suggested ponds', 'برك مقترحة لك'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final p in list) _Card(p, key: ValueKey(p['name']))])),
      ]),
    );
  }
}

class _Card extends ConsumerStatefulWidget {
  const _Card(this.pond, {super.key});
  final Map pond;
  @override
  ConsumerState<_Card> createState() => _CardState();
}

class _CardState extends ConsumerState<_Card> {
  var busy = false;

  Future<void> toggle(String name, bool joined) async {
    final s = ref.read(storeProvider);
    setState(() => busy = true);
    await sync(context, () async {
      await api('ponds/$name/${joined ? 'leave' : 'join'}', {});
      s.change(() => joined ? s.joined.remove(name) : s.joined.add(name));
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.pond['name'] as String;
    final about = '${widget.pond['about']}';
    final s = ref.watch(storeProvider);
    final joined = s.joined.contains(name);
    return GestureDetector(
      onTap: () => Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(builder: (_) => PondPage(name))),
      child: Container(
        width: 230,
        margin: const EdgeInsetsDirectional.only(end: 12),
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22), border: Border.all(color: CupertinoColors.systemGrey.withValues(alpha: .3))),
        child: Column(children: [
          Align(
              alignment: AlignmentDirectional.centerEnd,
              child: CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => s.change(() => s.flags.add('nosuggest:$name')),
                  child: Icon(CupertinoIcons.xmark,
                      size: 18, color: CupertinoColors.systemGrey, semanticLabel: t(context, 'Not interested', 'غير مهتم')))),
          Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [violet, teal])),
              child: Text(name[0].toUpperCase(),
                  style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: CupertinoColors.white))),
          const SizedBox(height: 10),
          Text('p/$name', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Text(t(context, 'Members: ${widget.pond['members']}', 'الأعضاء: ${widget.pond['members']}'),
              style: const TextStyle(fontSize: 12, color: CupertinoColors.systemGrey)),
          const SizedBox(height: 6),
          SizedBox(
              height: 40,
              child: Text(about.isEmpty ? t(context, 'A new pond waiting for you.', 'بركة جديدة في انتظارك.') : about,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: CupertinoColors.systemGrey))),
          const SizedBox(height: 10),
          SizedBox(
              width: double.infinity,
              child: CupertinoButton.filled(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  onPressed: busy ? null : () => toggle(name, joined),
                  child: busy
                      ? const CupertinoActivityIndicator()
                      : Text(joined ? t(context, 'Joined ✓', 'منضم ✓') : t(context, 'Join', 'انضمام')))),
        ]),
      ),
    );
  }
}

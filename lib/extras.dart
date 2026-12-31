import 'package:flutter/cupertino.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'models.dart';
import 'theme.dart';

/// Extra photos, link and poll of a post.
class Extras extends StatelessWidget {
  const Extras(this.post, this.store, {super.key});
  final Post post;
  final Store store;

  bool get closed => post.pollEndsAt?.isBefore(DateTime.now()) ?? false;

  /// A tap sends a single choice, or marks one of several.
  Future<void> choose(BuildContext context, int i) async {
    if (post.choice != null || closed) return;
    if (post.pollMulti) {
      store.change(() => post.picking.contains(i) ? post.picking.remove(i) : post.picking.add(i));
      return;
    }
    await send(context, [i]);
  }

  Future<void> send(BuildContext context, List<int> picks) async {
    if (online && store.user == null) return;
    var ok = !online;
    await sync(context, () async {
      await api('posts/${post.id}/poll', {'options': picks});
      ok = true;
    });
    if (!ok || post.choice != null) return;
    store.change(() {
      post.choice = picks.first;
      if (post.id != null) store.moreChoices[post.id!] = picks.sublist(1);
      for (final i in picks) {
        post.counts[i]++;
      }
      post.voters++;
      post.picking.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Several choices: each bar is the share of voters, not of choices.
    final total = post.pollMulti ? post.voters : post.counts.fold(0, (a, b) => a + b);
    final mine = {if (post.choice != null) post.choice!, ...?store.moreChoices[post.id], ...post.picking};
    final ends = post.pollEndsAt;
    final ended = ends != null && !ends.isAfter(DateTime.now());
    final show = !post.pollSealed && (post.choice != null || ended);
    final left = ends?.difference(DateTime.now());
    final url = Uri.tryParse(post.link ?? '');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, name) in post.images.indexed) PostImage(name, alt: post.altAt(i + (post.image == null ? 0 : 1))),
      if (url != null && url.scheme == 'https')
        CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => launchUrl(url, mode: LaunchMode.inAppBrowserView),
            child: Text(url.host)),
      for (var i = 0; i < post.poll.length; i++)
        CupertinoButton(
            padding: const EdgeInsets.symmetric(vertical: 4),
            onPressed: () => choose(context, i),
            // The result bar fills after voting.
            child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Stack(children: [
              Positioned.fill(child: TweenAnimationBuilder<double>(
                  tween: Tween(end: !show || total == 0 ? 0 : post.counts[i] / total),
                  duration: Duration(milliseconds: still(context) ? 0 : 600),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, __) => FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart, widthFactor: v,
                      child: ColoredBox(color: violet.withValues(alpha: mine.contains(i) ? .45 : .2))))),
              Padding(padding: const EdgeInsets.all(10), child: Row(children: [
                if (i < post.pollImages.length && post.pollImages[i].isNotEmpty)
                  Padding(padding: const EdgeInsetsDirectional.only(end: 10), child: PostThumb(post.pollImages[i], label: post.poll[i])),
                Expanded(child: Text('${mine.contains(i) ? '✓ ' : ''}${post.poll[i]}')),
                // Results show after voting or closing, unless sealed.
                if (show) Text('${total == 0 ? 0 : (post.counts[i] * 100 / total).round()}%'),
              ])),
            ]))),
      if (post.pollMulti && post.choice == null && !ended)
        CupertinoButton(
            onPressed: post.picking.isEmpty ? null : () => send(context, post.picking.toList()),
            child: Text(t(context, 'Vote (several allowed)', 'صوّت (يمكن أكثر من اختيار)'))),
      if (post.poll.isNotEmpty && left != null)
        Text(
            ended
                ? t(context, 'Voting closed', 'انتهى التصويت')
                : '${left.inHours >= 24 ? t(context, 'Ends in ${left.inDays}d', 'ينتهي بعد ${left.inDays} يوم') : t(context, 'Ends in ${left.inHours + 1}h', 'ينتهي بعد ${left.inHours + 1} ساعة')}'
                    '${post.pollSealed ? t(context, ' · results appear then', ' · تظهر النتائج وقتها') : ''}',
            style: const TextStyle(fontSize: 12, color: CupertinoColors.systemGrey)),
      if (post.poll.isNotEmpty) Text('$total ${t(context, 'votes', 'صوت')}'),
    ]);
  }
}

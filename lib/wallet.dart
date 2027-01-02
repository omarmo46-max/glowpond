import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'rank.dart';
import 'theme.dart';

/// Points, rank progress, the daily gift and the uses left of everything unlocked.
class WalletPage extends StatefulWidget {
  const WalletPage({super.key});
  @override
  State<WalletPage> createState() => _WalletState();
}

class _WalletState extends State<WalletPage> {
  dynamic s;
  var failed = false;

  @override
  void initState() {
    super.initState();
    load('shop');
  }

  Future<void> load(String path, [Object? body]) async {
    try {
      final next = await api(path, body);
      if (mounted) setState(() { s = next; failed = false; });
    } catch (e) {
      debugPrint('$e');
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'My wallet', 'محفظتي'))),
        child: SafeArea(
            child: s == null
                ? Center(child: failed
                    ? CupertinoButton(onPressed: () => load('shop'), child: Text(t(context, 'Try again', 'حاول تاني')))
                    : const CupertinoActivityIndicator())
                : ListView(padding: const EdgeInsets.all(16), children: [
                    Text('${s['points']} ${t(context, 'points', 'نقطة')}', textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                    Text('${t(context, ranks[s['rank']].$1, ranks[s['rank']].$2)} · Glow ${s['glow']}', textAlign: TextAlign.center),
                    if (s['next'] != null)
                      Container(
                          height: 8, margin: const EdgeInsets.all(12), alignment: AlignmentDirectional.centerStart, color: CupertinoColors.systemGrey.withValues(alpha: .3),
                          child: FractionallySizedBox(widthFactor: (s['score'] / s['next']).clamp(0.0, 1.0).toDouble(), child: Container(color: ranks[s['rank']].$3.last))),
                    if (s['resting'] == true)
                      Text(t(context, 'Your rank rested while you were away. Claim, post or comment to get it back.', 'رتبتك نزلت مؤقتاً لغيابك. استلم الهدية أو انشر أو علّق وهترجع.'), textAlign: TextAlign.center),
                    CupertinoButton.filled(
                        onPressed: s['canClaim'] == true ? () => load('shop/daily', {}) : null,
                        child: Text(s['canClaim'] == true
                            ? t(context, 'Claim ${s['daily']} points', 'استلم ${s['daily']} نقطة')
                            : t(context, 'Come back tomorrow', 'ارجع بكرة'))),
                    if ((s['nextGlow'] ?? 0) > s['glow'])
                      Text(t(context, 'The next rank also needs ${s['nextGlow']} Glow from others', 'الرتبة الجاية محتاجة كمان ${s['nextGlow']} Glow من تفاعل الناس'), textAlign: TextAlign.center),
                    CupertinoListSection.insetGrouped(header: Text(t(context, 'Today\'s tasks', 'مهام النهارده')), children: [
                      for (final q in s['quests'] as List)
                        CupertinoListTile(
                            title: Text(q['id'] == 'post' ? t(context, 'Share a post', 'انشر منشور') : t(context, 'Comment on 3 people\'s posts', 'علّق على 3 منشورات لناس تانية')),
                            subtitle: Text('${q['done']} / ${q['goal']} · +${q['points']} ${t(context, 'points', 'نقطة')}'),
                            trailing: q['claimed'] == true
                                ? const Icon(CupertinoIcons.check_mark_circled_solid)
                                : CupertinoButton(padding: EdgeInsets.zero, onPressed: q['done'] >= q['goal'] ? () => load('shop/quest', {'id': q['id']}) : null, child: Text(t(context, 'Claim', 'استلم')))),
                    ]),
                    CupertinoListSection.insetGrouped(header: Text(t(context, 'Uses left', 'الاستخدامات المتبقية')), children: [
                      for (final i in (s['items'] as List).where((i) => i['left'] > 0))
                        CupertinoListTile(title: Text((i['item'] as String).split(':').last.replaceAll('_', ' ')), trailing: Text('${i['left']} / ${i['uses']}')),
                    ]),
                  ])),
      );
}

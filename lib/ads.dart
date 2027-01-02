import 'package:flutter/cupertino.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'theme.dart';

Future<List>? _ads;
final _seen = <String, int>{};

/// The first ad for [placement] still under its per-run limit.
Map? pickAd(List ads, String placement, Map<String, int> seen) {
  for (final a in ads) {
    if (a['placement'] == placement && (seen[a['id']] ?? 0) < a['perRun']) return a;
  }
  return null;
}

/// A clearly labelled ad, or nothing.
class AdSlot extends StatefulWidget {
  const AdSlot(this.placement, {super.key});
  final String placement;
  @override
  State<AdSlot> createState() => _AdState();
}

class _AdState extends State<AdSlot> {
  Map? ad;
  var hidden = false;

  @override
  void initState() {
    super.initState();
    if (online) load();
  }

  Future<void> load() async {
    try {
      final list = await (_ads ??= api('ads').then((r) => r as List));
      final found = pickAd(list, widget.placement, _seen);
      if (found == null || !mounted) return;
      _seen.update(found['id'], (n) => n + 1, ifAbsent: () => 1);
      setState(() => ad = found);
    } catch (e) {
      _ads = null; // Try again next time.
      debugPrint('$e');
    }
  }

  Future<void> open() async {
    final a = ad!;
    api('ads/${a['id']}/click', {}).then((_) {}, onError: (Object _) {});
    await launchUrl(Uri.parse(a['url']), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final a = ad;
    if (a == null || hidden) return const SizedBox.shrink();
    final host = Uri.tryParse('${a['url']}')?.host ?? '';
    const grey = TextStyle(color: CupertinoColors.systemGrey, fontSize: 13);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
          border: Border.symmetric(horizontal: BorderSide(color: CupertinoColors.systemGrey.withValues(alpha: .3)))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(CupertinoIcons.speaker_2_fill, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text('$host · ${t(context, 'Ad', 'إعلان')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: grey)),
          CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => setState(() => hidden = true),
              child: Icon(CupertinoIcons.xmark, size: 16, semanticLabel: t(context, 'Hide ad', 'إخفاء الإعلان'))),
        ]),
        GestureDetector(
            onTap: open,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text('${a['text']}', maxLines: 4, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
              if (a['image'] != null) ...[
                const SizedBox(width: 12),
                ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.network('$apiUrl/media/${a['image']}', width: 150, height: 110, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink())),
              ],
            ])),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text(host, maxLines: 1, overflow: TextOverflow.ellipsis, style: grey)),
          CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              color: CupertinoColors.systemGrey.withValues(alpha: .2),
              borderRadius: BorderRadius.circular(22),
              onPressed: open,
              child: Text(t(context, 'Learn more', 'مزيد من المعلومات'),
                  style: TextStyle(fontSize: 15, color: CupertinoTheme.of(context).textTheme.textStyle.color))),
        ]),
      ]),
    );
  }
}

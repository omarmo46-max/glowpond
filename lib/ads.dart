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
    return CupertinoListSection.insetGrouped(
        header: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(t(context, 'Ad', 'إعلان')),
          CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => setState(() => hidden = true),
              child: Icon(CupertinoIcons.xmark, size: 16, semanticLabel: t(context, 'Hide ad', 'إخفاء الإعلان'))),
        ]),
        children: [
          if (a['image'] != null)
            Image.network('$apiUrl/media/${a['image']}',
                height: 140, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          CupertinoListTile(title: Text(a['text'], maxLines: 3), trailing: const CupertinoListTileChevron(), onTap: open),
        ]);
  }
}

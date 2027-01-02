import 'package:flutter/cupertino.dart';
import 'motion.dart';
import 'packs.dart';
import 'theme.dart';

/// Free packs of the app's own stickers.
class StickerStore extends StatefulWidget {
  const StickerStore({super.key});
  @override
  State<StickerStore> createState() => _StoreState();
}

class _StoreState extends State<StickerStore> {
  final progress = <String, double>{};

  Future<void> get(String pack) async {
    setState(() => progress[pack] = 0);
    try {
      await downloadPack(pack, (v) {
        if (mounted) setState(() => progress[pack] = v);
      });
    } catch (e) {
      debugPrint('$e');
      if (mounted) toast(context, t(context, 'Download failed. Try again.', 'فشل التنزيل. حاول مرة أخرى.'));
    }
    if (mounted) setState(() => progress.remove(pack));
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Sticker store', 'متجر الملصقات'))),
        child: SafeArea(child: ListView(children: [
          if (!packs.values.every((p) => p.every(installed)))
            CupertinoButton(
                onPressed: progress.isEmpty
                    ? () async {
                        for (final id in packs.keys) {
                          if (mounted && !packs[id]!.every(installed)) await get(id);
                        }
                      }
                    : null,
                child: Text(t(context, 'Download all', 'تنزيل الكل'))),
          for (final e in packs.entries)
            CupertinoListSection.insetGrouped(
                header: Text('${switch (e.key) {
                  'bloop' => 'Bloop',
                  'frog' => t(context, 'Frog', 'الضفدع'),
                  'cat' => t(context, 'Cats', 'قطط'),
                  'ghost' => t(context, 'Ghosts', 'أشباح'),
                  'food' => t(context, 'Food', 'أكل'),
                  'game' => t(context, 'Games', 'ألعاب'),
                  _ => t(context, 'Fun', 'متنوع'),
                }} · ${e.value.length} · ${t(context, 'Free', 'مجاني')}'),
                children: [
                  Padding(
                      padding: const EdgeInsets.all(12),
                      child: Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final name in e.value)
                          Image(image: stickerImage(name, true), width: 56, height: 56, semanticLabel: name.replaceAll('_', ' '),
                              errorBuilder: (_, __, ___) => const SizedBox(width: 56, height: 56, child: Icon(CupertinoIcons.cloud))),
                      ])),
                  if (e.value.every(installed))
                    CupertinoListTile(title: Text(t(context, 'Downloaded', 'تم التنزيل')))
                  else if (progress[e.key] != null)
                    CupertinoListTile(title: Text('${(progress[e.key]! * 100).round()}%'), trailing: const CupertinoActivityIndicator())
                  else
                    CupertinoButton(onPressed: () => get(e.key), child: Text(t(context, 'Download', 'تنزيل'))),
                ]),
        ])),
      );
}

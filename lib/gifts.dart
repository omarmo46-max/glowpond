import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'progress.dart';
import 'theme.dart';

const _names = {
  'rose': ('Rose', 'وردة'), 'tulip': ('Tulip', 'توليب'), 'daisy': ('Daisy', 'أقحوان'),
  'sunflower': ('Sunflower', 'عباد الشمس'), 'blossom': ('Blossom', 'زهر الكرز'), 'bear_brown': ('Brown bear', 'دبدوب بني'),
  'hibiscus': ('Hibiscus', 'كركديه'), 'bouquet': ('Bouquet', 'بوكيه ورد'), 'bear_pink': ('Pink bear', 'دبدوب بينك'),
  'chocolate': ('Chocolate', 'شوكولاتة'), 'balloon': ('Balloon', 'بالونة'), 'lotus': ('Lotus', 'لوتس'),
  'bear_blue': ('Blue bear', 'دبدوب أزرق'), 'bear_violet': ('Violet bear', 'دبدوب بنفسجي'), 'cake': ('Cake', 'تورتة'),
  'bear_gold': ('Golden bear', 'دبدوب دهبي'), 'crown': ('Crown', 'تاج'), 'diamond': ('Diamond', 'ماسة'),
  'perfume': ('Perfume', 'برفان'), 'ring': ('Ring', 'خاتم'), 'necklace': ('Necklace', 'عقد لولي'),
  'giftbox': ('Gift box', 'علبة هدية'), 'star': ('Star', 'نجمة'), 'swan': ('Crystal swan', 'بجعة كريستال'),
};

Widget _art(String id, double size) => Image.asset('assets/art/gifts/$id.webp',
    width: size, height: size, semanticLabel: _names[id]?.$1, errorBuilder: (c, e, s) => Text('🎁', style: TextStyle(fontSize: size * .6)));

String _label(BuildContext c, String id) => t(c, _names[id]?.$1 ?? id, _names[id]?.$2 ?? id);

/// Received gifts and latest senders, shown on the profile. Hidden when there are none.
class GiftShelf extends StatefulWidget {
  const GiftShelf(this.name, {super.key});
  final String name;
  @override
  State<GiftShelf> createState() => _GiftShelfState();
}

class _GiftShelfState extends State<GiftShelf> {
  List got = [], recent = [];

  Future<void> load() async {
    try {
      final data = await api('gifts/${widget.name}');
      if (!mounted) return;
      setState(() {
        got = (data['gifts'] as List).where((g) => g['received'] > 0).toList();
        recent = data['recent'] as List;
      });
    } catch (_) {
      // The profile still works without the shelf.
    }
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Widget build(BuildContext context) => got.isEmpty
      ? const SizedBox.shrink()
      : Column(children: [
          Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 8, children: [
            for (final g in got) Column(mainAxisSize: MainAxisSize.min, children: [_art(g['id'], 56), Text('× ${g['received']}', style: const TextStyle(fontSize: 11))]),
          ]),
          for (final r in recent.take(3))
            Text('${r['from']} · ${_label(context, r['gift'])}', style: const TextStyle(fontSize: 12, color: CupertinoColors.systemGrey)),
        ]);
}

class GiftsPage extends StatefulWidget {
  const GiftsPage(this.name, {super.key, required this.own});
  final String name;
  final bool own;
  @override
  State<GiftsPage> createState() => _GiftsPageState();
}

class _GiftsPageState extends State<GiftsPage> {
  List? gifts;
  bool busy = false;

  Future<void> load() => sync(context, () async {
        final data = await api('gifts/${widget.name}');
        if (mounted) setState(() => gifts = data['gifts'] as List);
      });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> send(String id) async {
    if (busy) return;
    final yes = await showCupertinoDialog<bool>(
        context: context,
        builder: (d) => CupertinoAlertDialog(
              title: Text('${_label(d, id)} ← ${widget.name}'),
              content: _art(id, 110),
              actions: [
                CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(t(d, 'Cancel', 'إلغاء'))),
                CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(d, true), child: Text(t(d, 'Send', 'ابعت'))),
              ],
            ));
    if (yes != true || !mounted) return;
    setState(() => busy = true);
    await sync(context, () async {
      await api('gifts/${widget.name}', {'gift': id});
      await load();
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final all = gifts;
    final shown = all == null ? [] : (widget.own ? all.where((g) => g['received'] > 0).toList() : all);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Gifts', 'الهدايا'))),
      child: SafeArea(
          child: all == null
              ? Center(child: CupertinoButton(onPressed: load, child: const CupertinoActivityIndicator()))
              : shown.isEmpty
                  ? Center(child: Text(t(context, 'No gifts yet', 'لسه مفيش هدايا')))
                  : GridView.extent(maxCrossAxisExtent: 130, padding: const EdgeInsets.all(12), childAspectRatio: .8, children: [
                      for (final g in shown)
                        CupertinoButton(
                          padding: const EdgeInsets.all(4),
                          onPressed: widget.own || g['locked'] || busy ? null : () => send(g['id']),
                          child: Column(children: [
                            Opacity(opacity: !widget.own && g['locked'] ? .35 : 1, child: _art(g['id'], 72)),
                            Text(t(context, _names[g['id']]?.$1 ?? g['id'], _names[g['id']]?.$2 ?? g['id']), style: const TextStyle(fontSize: 12)),
                            Text(
                                !widget.own && g['locked']
                                    ? '🔒 ${levels.lastWhere((l) => g['need'] >= l.$1).$2} · ${g['need']} Glow'
                                    : '× ${g['received']}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 10)),
                          ]),
                        ),
                    ])),
    );
  }
}

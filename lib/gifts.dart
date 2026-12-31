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
};
const _tints = {'bear_brown': Color(0xFF8D6E63), 'bear_pink': pink, 'bear_blue': Color(0xFF42A5F5), 'bear_violet': violet, 'bear_gold': yellow};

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
                            Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(shape: BoxShape.circle, color: (_tints[g['id']] ?? teal).withOpacity(.25)),
                                child: Text(g['emoji'], style: const TextStyle(fontSize: 36))),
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

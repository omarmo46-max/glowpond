import 'shop.dart';
import 'dart:async';
import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'models.dart';
import 'api.dart';
import 'gift_fx.dart';
import 'progress.dart';
import 'theme.dart';

const _names = {
  'rose': ('Rose', 'وردة'), 'tulip': ('Tulip', 'توليب'), 'daisy': ('Daisy', 'أقحوان'),
  'sunflower': ('Sunflower', 'عباد الشمس'), 'blossom': ('Blossom', 'زهر الكرز'), 'bear_brown': ('Brown bear', 'دبدوب بني'),
  'hibiscus': ('Hibiscus', 'كركديه'), 'bouquet': ('Bouquet', 'بوكيه ورد'), 'bear_pink': ('Pink bear', 'دبدوب وردي'),
  'chocolate': ('Chocolate', 'شوكولاتة'), 'balloon': ('Balloon', 'بالونة'), 'lotus': ('Lotus', 'لوتس'),
  'bear_blue': ('Blue bear', 'دبدوب أزرق'), 'bear_violet': ('Violet bear', 'دبدوب بنفسجي'), 'cake': ('Cake', 'كعكة'),
  'bear_gold': ('Golden bear', 'دبدوب ذهبي'), 'crown': ('Crown', 'تاج'), 'diamond': ('Diamond', 'ماسة'),
  'perfume': ('Perfume', 'عطر'), 'ring': ('Ring', 'خاتم'), 'necklace': ('Necklace', 'عقد لؤلؤ'),
  'giftbox': ('Gift box', 'علبة هدية'), 'star': ('Star', 'نجمة'), 'swan': ('Crystal swan', 'بجعة كريستال'),
};

Widget _art(String id, double size) => Image.asset('assets/art/gifts/$id.webp',
    width: size, height: size, semanticLabel: _names[id]?.$1, errorBuilder: (c, e, s) => Text('🎁', style: TextStyle(fontSize: size * .6)));

/// A soft glow behind a gift, warmer for rarer ones.
Widget giftPlate(int need, Widget child) {
  final color = need >= 1000 ? const Color(0xFFFFC53D) : need >= 200 ? pink : need >= 50 ? violet : teal;
  return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: RadialGradient(colors: [color.withValues(alpha: .34), color.withValues(alpha: .08)]),
          border: Border.all(color: color.withValues(alpha: .35))),
      child: child);
}

String giftName(BuildContext c, String id) => t(c, _names[id]?.$1 ?? id, _names[id]?.$2 ?? id);

/// A gentle float for gifts on display. Still when the system asks for less motion.
class _Float extends StatefulWidget {
  const _Float({required this.phase, required this.child});
  final double phase;
  final Widget child;
  @override
  State<_Float> createState() => _FloatState();
}

class _FloatState extends State<_Float> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(seconds: 3));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? c.stop() : c.repeat();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: c,
      child: widget.child,
      builder: (_, child) => Transform.translate(offset: Offset(0, 3 * sin((c.value + widget.phase) * 2 * pi)), child: child));
}

/// One small row on the profile; tapping it opens the gifts page. Hidden when empty.
class GiftShelf extends StatefulWidget {
  const GiftShelf(this.name, {super.key, required this.onOpen});
  final String name;
  final VoidCallback onOpen;
  @override
  State<GiftShelf> createState() => _GiftShelfState();
}

class _GiftShelfState extends State<GiftShelf> {
  List got = [];

  Future<void> load() async {
    try {
      final data = await api('gifts/${widget.name}');
      if (!mounted) return;
      setState(() => got = (data['gifts'] as List).where((g) => g['received'] > 0).toList());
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
  Widget build(BuildContext context) {
    if (got.isEmpty) return const SizedBox.shrink();
    final total = got.fold<int>(0, (n, g) => n + (g['received'] as int));
    return CupertinoButton(
        padding: const EdgeInsets.symmetric(vertical: 6),
        onPressed: widget.onOpen,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          // The rarest gifts come last in the server's list, so show those first.
          for (final (i, g) in got.reversed.take(5).indexed)
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: _Float(phase: i / 5, child: _art(g['id'], 36))),
          const SizedBox(width: 8),
          Text('$total ›', style: const TextStyle(fontSize: 14)),
        ]));
  }
}

/// Plays each newly received gift once, wherever the receiver is in the app.
class GiftArrivals extends StatefulWidget {
  const GiftArrivals({super.key, required this.child});
  final Widget child;
  @override
  State<GiftArrivals> createState() => _ArrivalsState();
}

class _ArrivalsState extends State<GiftArrivals> with WidgetsBindingObserver {
  Timer? timer;
  var showing = false;

  @override
  void initState() {
    super.initState();
    if (!online) return;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      refreshSession(ProviderScope.containerOf(context, listen: false).read(storeProvider));
      check();
    });
    timer = Timer.periodic(const Duration(seconds: 30), (_) => check());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> check() async {
    final life = WidgetsBinding.instance.lifecycleState;
    if (showing || !mounted || (life != null && life != AppLifecycleState.resumed)) return;
    showing = true;
    try {
      final fresh = await api('gifts/me/new') as List;
      if (fresh.isNotEmpty && mounted) {
        final shown = showCupertinoDialog<bool>(context: context, barrierDismissible: true, builder: (_) => _Arrival(fresh));
        giftBurst(context, '${fresh.first['gift']}');
        final back = await shown;
        await api('gifts/me/seen', {'before': fresh.first['at']});
        if (back == true && mounted) {
          // Not awaited, so a later gift can still arrive while the page is open.
          Navigator.of(context).push(CupertinoPageRoute<void>(
              builder: (_) => GiftsPage(fresh.first['from'], own: false, send: true)));
        }
      }
    } catch (_) {
      // Signed out or offline: the next check tries again.
    } finally {
      showing = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The gift drops in, wobbles for a moment, then floats.
class _Arrival extends StatelessWidget {
  const _Arrival(this.gifts);
  final List gifts;

  @override
  Widget build(BuildContext context) {
    final g = gifts.first;
    final still = MediaQuery.disableAnimationsOf(context);
    return CupertinoAlertDialog(
      title: Text(t(context, '${g['from']} sent you a gift', '${g['from']} أرسل لك هدية')),
      content: Column(children: [
        const SizedBox(height: 12),
        TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: still ? Duration.zero : const Duration(milliseconds: 2400),
            builder: (_, v, child) => Transform.translate(
                offset: Offset(0, -90 * (1 - Curves.bounceOut.transform((v * 2).clamp(0.0, 1.0)))),
                child: Transform.rotate(
                    angle: .22 * sin(v * 8 * pi) * (1 - v),
                    child: Transform.scale(scale: .4 + .6 * Curves.easeOutBack.transform(v.clamp(0.0, 1.0)), child: child))),
            child: _Float(phase: 0, child: _art(g['gift'], 130))),
        const SizedBox(height: 8),
        Text(giftName(context, g['gift'])),
        if (gifts.length > 1) Text(t(context, 'and more in your gifts', 'وهناك هدايا أخرى في صفحة هداياك')),
      ]),
      actions: [
        CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, true), child: Text(t(context, 'Send one back', 'رد الهدية'))),
        CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(context, false), child: Text(t(context, 'Lovely', 'شكراً لك'))),
      ],
    );
  }
}

class GiftsPage extends StatefulWidget {
  const GiftsPage(this.name, {super.key, required this.own, this.send = false});
  final String name;
  final bool own, send;
  @override
  State<GiftsPage> createState() => _GiftsPageState();
}

class _GiftsPageState extends State<GiftsPage> {
  List? gifts;
  List recent = [];
  bool busy = false;
  late bool sending = widget.send;

  Future<void> load() => sync(context, () async {
        final data = await api('gifts/${widget.name}');
        if (mounted) {
          setState(() {
            gifts = data['gifts'] as List;
            recent = data['recent'] as List;
          });
        }
      });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> send(String id) async {
    if (busy) return;
    if (!await ensureUnlocked(context, 'gift:$id') || !mounted) return;
    final yes = await showCupertinoDialog<bool>(
        context: context,
        builder: (d) => CupertinoAlertDialog(
              title: Text('${giftName(d, id)} ← ${widget.name}'),
              content: _art(id, 110),
              actions: [
                CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(t(d, 'Cancel', 'إلغاء'))),
                CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(d, true), child: Text(t(d, 'Send', 'إرسال'))),
              ],
            ));
    if (yes != true || !mounted) return;
    setState(() => busy = true);
    await sync(context, () async {
      await api('gifts/${widget.name}', {'gift': id});
      if (mounted) giftBurst(context, id);
      await load();
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final all = gifts;
    final shown = all == null ? [] : (!sending ? all.where((g) => g['received'] > 0).toList() : all);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Gifts', 'الهدايا'))),
      child: SafeArea(child: Column(children: [
        if (!widget.own)
          Padding(
              padding: const EdgeInsets.all(10),
              child: CupertinoSlidingSegmentedControl<bool>(
                  groupValue: sending,
                  onValueChanged: (v) => setState(() => sending = v ?? false),
                  children: {
                    false: Text(t(context, 'Received', 'المستلمة')),
                    true: Text(t(context, 'Send a gift', 'إرسال هدية')),
                  })),
        Expanded(
          child: all == null
              ? Center(child: CupertinoButton(onPressed: load, child: const CupertinoActivityIndicator()))
              : shown.isEmpty
                  ? Center(child: Text(t(context, 'No gifts yet', 'لا توجد هدايا بعد')))
                  : GridView.extent(maxCrossAxisExtent: 130, padding: const EdgeInsets.all(12), childAspectRatio: .72, children: [
                      for (final g in shown)
                        CupertinoButton(
                          padding: const EdgeInsets.all(4),
                          onPressed: !sending || g['locked'] || busy ? null : () => send(g['id']),
                          child: Column(children: [
                            Opacity(opacity: sending && g['locked'] ? .35 : 1, child: giftPlate(g['need'], _art(g['id'], 72))),
                            Text(t(context, _names[g['id']]?.$1 ?? g['id'], _names[g['id']]?.$2 ?? g['id']), style: const TextStyle(fontSize: 12)),
                            Text(
                                sending && g['locked']
                                    ? '🔒 ${g['need']} Glow'
                                    : '× ${g['received']}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 10)),
                          ]),
                        ),
                    ])),
        if (!sending && recent.isNotEmpty)
          Padding(
              padding: const EdgeInsets.all(8),
              child: Text(recent.take(3).map((r) => '${r['from']} · ${giftName(context, r['gift'])}').join('\n'),
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: CupertinoColors.systemGrey))),
      ])),
    );
  }
}

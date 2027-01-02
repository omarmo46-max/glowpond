import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'gift_flight.dart';
import 'gifts.dart';
import 'models.dart';
import 'shop.dart';
import 'theme.dart';

/// Gift counts of one post and its comments: {item id: {gift: count}}.
final contentGifts = FutureProvider.autoDispose.family<Map, String>((ref, postId) async =>
    online && ref.watch(storeProvider.select((s) => s.user)) != null ? await api('gifts/on/post/$postId') as Map : const {});

/// All gifts on one item, or null while they are still loading.
int? giftTotal(Map? all, String id) =>
    all == null ? null : ((all[id] as Map?)?.values.fold<int>(0, (sum, n) => sum + (n as int)) ?? 0);

Widget _art(String id, double size) => Image.asset('assets/art/gifts/$id.webp',
    width: size, height: size, errorBuilder: (_, __, ___) => Icon(CupertinoIcons.gift, size: size));

/// The gift counters on screen, by post or comment id, so a gift can fly to one.
final _counters = <String, List<State>>{};

Rect? _rectOf(BuildContext context) {
  final box = context.mounted ? context.findRenderObject() as RenderBox? : null;
  return box == null || !box.attached || !box.hasSize ? null : box.localToGlobal(Offset.zero) & box.size;
}

/// The counter's position, kept on screen. Without a counter (a card in the feed)
/// the gift lands near the bottom of the card it was sent from.
Offset _target(String id, BuildContext context) {
  final screen = MediaQuery.sizeOf(context);
  final counter = _counters[id]?.lastOrNull;
  final rect = counter == null ? null : _rectOf(counter.context);
  final card = _rectOf(context);
  final at = rect != null
      ? rect.centerLeft + const Offset(16, 0)
      : card != null
          ? card.bottomCenter - const Offset(0, 24)
          : screen.center(Offset.zero);
  return Offset(at.dx.clamp(24.0, screen.width - 24), at.dy.clamp(80.0, screen.height - 100));
}

/// Lets the person choose a gift for a post or a comment, then flies it there.
Future<void> giveGift(BuildContext context, WidgetRef ref, {required String kind, required String id, required String postId}) =>
    sync(context, () async {
      final me = ref.read(storeProvider).user;
      if (me == null) return;
      final container = ProviderScope.containerOf(context, listen: false);
      final data = await api('gifts/$me') as Map;
      if (!context.mounted) return;
      final pick = await showCupertinoModalPopup<(String, Rect)>(
          context: context, builder: (_) => _Picker(data['gifts'] as List));
      if (pick == null || !context.mounted) return;
      final (gift, from) = pick;
      if (!await ensureUnlocked(context, 'gift:$gift') || !context.mounted) return;
      try {
        await api('gifts/on/$kind/$id', {'gift': gift});
      } on ApiError catch (e) {
        // The general texts for these two say something else.
        if (e.status != 409 && e.status != 429) rethrow;
        if (!context.mounted) return;
        throw Exception(e.status == 409
            ? t(context, 'You already gave a gift here.', 'لقد أرسلت هدية هنا من قبل.')
            : t(context, 'You reached 30 gifts today. Try again tomorrow.', 'وصلت إلى 30 هدية اليوم. حاول غداً.'));
      }
      if (!context.mounted) return;
      // The count changes when the gift lands, not before.
      flyGift(context, gift: gift, from: from, to: _target(id, context), onLand: () => container.invalidate(contentGifts(postId)));
    });

class _Picker extends StatelessWidget {
  const _Picker(this.gifts);
  final List gifts;

  @override
  Widget build(BuildContext context) => Container(
        height: MediaQuery.sizeOf(context).height * .6,
        decoration: BoxDecoration(
            color: CupertinoTheme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
        child: DefaultTextStyle(
          style: CupertinoTheme.of(context).textTheme.textStyle,
          child: SafeArea(
              top: false,
              child: Column(children: [
                Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 4),
                    child: Text(t(context, 'Send a gift', 'إرسال هدية'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))),
                Expanded(
                    child: GridView.extent(
                        maxCrossAxisExtent: 112,
                        childAspectRatio: .8,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        padding: const EdgeInsets.all(12),
                        children: [for (final g in gifts) _Tile(g as Map, key: ValueKey(g['id']))])),
              ])),
        ),
      );
}

/// One gift in the picker. It swells under the finger.
class _Tile extends StatefulWidget {
  const _Tile(this.gift, {super.key});
  final Map gift;
  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  var held = false;

  @override
  Widget build(BuildContext context) {
    final id = '${widget.gift['id']}', locked = widget.gift['locked'] == true, need = widget.gift['need'] as int;
    return Semantics(
      button: true,
      enabled: !locked,
      label: giftName(context, id),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: locked ? null : (_) => setState(() => held = true),
        onTapCancel: () => setState(() => held = false),
        onTapUp: locked ? null : (_) => setState(() => held = false),
        onTap: locked
            ? null
            : () => Navigator.pop(context, (id, _rectOf(context) ?? MediaQuery.sizeOf(context).center(Offset.zero) & const Size(80, 80))),
        child: Opacity(
          opacity: locked ? .4 : 1,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            AnimatedScale(
                scale: held ? 1.22 : 1,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutBack,
                child: giftPlate(need, _art(id, 58))),
            const SizedBox(height: 4),
            Text(giftName(context, id), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            if (locked) Text('🔒 $need', style: const TextStyle(fontSize: 11, color: CupertinoColors.systemGrey)),
          ]),
        ),
      ),
    );
  }
}

/// The gifts an item received, each with its count. It stays in the tree when
/// empty, so the first gift has a place to fly to.
class GiftChips extends ConsumerStatefulWidget {
  const GiftChips({super.key, required this.postId, required this.id});
  final String postId, id;

  @override
  ConsumerState<GiftChips> createState() => _GiftChipsState();
}

class _GiftChipsState extends ConsumerState<GiftChips> {
  @override
  void initState() {
    super.initState();
    _counters.putIfAbsent(widget.id, () => []).add(this);
  }

  @override
  void didUpdateWidget(GiftChips old) {
    super.didUpdateWidget(old);
    if (old.id == widget.id) return;
    _forget(old.id);
    _counters.putIfAbsent(widget.id, () => []).add(this);
  }

  void _forget(String id) {
    _counters[id]?.remove(this);
    if (_counters[id]?.isEmpty ?? false) _counters.remove(id);
  }

  @override
  void dispose() {
    _forget(widget.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final got = ref.watch(contentGifts(widget.postId)).valueOrNull?[widget.id] as Map?;
    if (got == null) return const SizedBox(width: double.infinity, height: 1);
    return Wrap(spacing: 10, children: [
      for (final e in got.entries)
        // The chip pops in, and again each time its count changes.
        TweenAnimationBuilder<double>(
            key: ValueKey('${e.key}:${e.value}'),
            tween: Tween(begin: still(context) ? 1 : 0, end: 1),
            duration: const Duration(milliseconds: 600),
            curve: Curves.elasticOut,
            builder: (_, v, chip) => Transform.scale(scale: .4 + .6 * v, child: chip),
            child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    color: yellow.withValues(alpha: .18),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: yellow.withValues(alpha: .6))),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  _art('${e.key}', 22),
                  Text(' ${e.value}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                ]))),
    ]);
  }
}

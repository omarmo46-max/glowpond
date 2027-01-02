import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'gift_fx.dart';
import 'models.dart';
import 'theme.dart';

/// Gift counts of one post and its comments: {item id: {gift: count}}.
final contentGifts = FutureProvider.autoDispose.family<Map, String>((ref, postId) async =>
    online && ref.watch(storeProvider.select((s) => s.user)) != null ? await api('gifts/on/post/$postId') as Map : const {});

/// All gifts on one item, or null while they are still loading.
int? giftTotal(Map? all, String id) =>
    all == null ? null : ((all[id] as Map?)?.values.fold<int>(0, (sum, n) => sum + (n as int)) ?? 0);

Widget _art(String id, double size) => Image.asset('assets/art/gifts/$id.webp',
    width: size, height: size, errorBuilder: (_, __, ___) => Icon(CupertinoIcons.gift, size: size));

/// Lets the person choose a gift for a post or a comment, then sends it with its effect.
Future<void> giveGift(BuildContext context, WidgetRef ref, {required String kind, required String id, required String postId}) =>
    sync(context, () async {
      final me = ref.read(storeProvider).user;
      if (me == null) return;
      final data = await api('gifts/$me') as Map;
      if (!context.mounted) return;
      final pick = await showCupertinoModalPopup<String>(
          context: context,
          builder: (c) => Container(
                height: 380,
                color: CupertinoTheme.of(c).scaffoldBackgroundColor,
                child: SafeArea(
                    top: false,
                    child: GridView.extent(maxCrossAxisExtent: 90, padding: const EdgeInsets.all(12), children: [
                      for (final g in data['gifts'] as List)
                        CupertinoButton(
                            key: ValueKey(g['id']),
                            padding: EdgeInsets.zero,
                            onPressed: g['locked'] == true ? null : () => Navigator.pop(c, '${g['id']}'),
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              Opacity(opacity: g['locked'] == true ? .35 : 1, child: _art(g['id'], 52)),
                              Text(g['locked'] == true ? '🔒 ${g['need']}' : '${g['emoji']}', style: const TextStyle(fontSize: 12)),
                            ])),
                    ])),
              ));
      if (pick == null || !context.mounted) return;
      try {
        await api('gifts/on/$kind/$id', {'gift': pick});
      } on ApiError catch (e) {
        // The general texts for these two say something else.
        if (e.status != 409 && e.status != 429) rethrow;
        if (!context.mounted) return;
        throw Exception(e.status == 409
            ? t(context, 'You already gave a gift here.', 'لقد أرسلت هدية هنا من قبل.')
            : t(context, 'You reached 30 gifts today. Try again tomorrow.', 'وصلت إلى 30 هدية اليوم. حاول غداً.'));
      }
      if (!context.mounted) return;
      giftBurst(context, pick);
      ref.invalidate(contentGifts(postId));
    });

/// The gifts an item received, each with its count.
class GiftChips extends ConsumerWidget {
  const GiftChips({super.key, required this.postId, required this.id});
  final String postId, id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final got = ref.watch(contentGifts(postId)).valueOrNull?[id] as Map?;
    if (got == null) return const SizedBox.shrink();
    return Wrap(spacing: 10, children: [
      for (final e in got.entries)
        Row(mainAxisSize: MainAxisSize.min, children: [
          _art('${e.key}', 22),
          Text(' ${e.value}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ]),
    ]);
  }
}

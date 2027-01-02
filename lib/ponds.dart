import 'package:flutter/cupertino.dart';
import 'pond_pages.dart';
import 'pond_hub.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'feed.dart';
import 'models.dart';
import 'moderation.dart';
import 'motion.dart';
import 'theme.dart';

Future<String?> ask(BuildContext context, String title, [String initial = '']) {
  var value = initial;
  return showCupertinoDialog<String>(
      context: context,
      builder: (c) => CupertinoAlertDialog(
            title: Text(title),
            content: CupertinoTextFormFieldRow(initialValue: initial, maxLines: 4, minLines: 1, onChanged: (v) => value = v),
            actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
              CupertinoDialogAction(onPressed: () => Navigator.pop(c, value.trim()), child: const Text('OK')),
            ],
          ));
}

class Ponds extends ConsumerStatefulWidget {
  const Ponds({super.key});
  @override
  ConsumerState<Ponds> createState() => _PondsState();
}

class _PondsState extends ConsumerState<Ponds> {
  var query = '', filter = 'all';

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final list = s.ponds.keys
        .where((p) => p.contains(query) && (filter == 'all' || s.joined.contains(p) == (filter == 'joined')))
        .toList()
      ..sort();
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(middle: Text('Ponds')),
      child: SafeArea(child: ListView(children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: CupertinoSearchTextField(
                placeholder: t(context, 'Search Ponds', 'ابحث في Ponds'),
                onChanged: (v) => setState(() => query = v.trim().toLowerCase()))),
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: CupertinoSlidingSegmentedControl<String>(
              groupValue: filter,
              onValueChanged: (v) => setState(() => filter = v!),
              children: {
                'all': Text(t(context, 'All', 'الكل')),
                'joined': Text(t(context, 'Joined', 'المنضم إليها')),
                'other': Text(t(context, 'Discover', 'اكتشف')),
              },
            )),
        if (list.isEmpty)
          Padding(padding: const EdgeInsets.all(32), child: Text(t(context, 'No matching Ponds.', 'لا توجد Ponds مطابقة.'), textAlign: TextAlign.center))
        else
          CupertinoListSection.insetGrouped(children: [
            for (final p in list)
              CupertinoListTile(
                  leading: const Icon(CupertinoIcons.circle_grid_hex),
                  title: Text('p/$p'),
                  subtitle: s.joined.contains(p) ? Text(t(context, 'Joined', 'منضم')) : null,
                  trailing: const CupertinoListTileChevron(),
                  onTap: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => PondPage(p)))),
          ]),
        if (s.user != null)
          CupertinoButton(
              child: Text(t(context, 'Create a Pond', 'أنشئ Pond')),
              onPressed: () async {
                final name = (await ask(context, t(context, 'Pond name', 'اسم المجتمع')))?.toLowerCase();
                if (name == null || !context.mounted) return;
                if (!RegExp(r'^[a-z0-9_]{3,21}$').hasMatch(name)) {
                  return toast(context, t(context, 'Use 3 to 21 letters, numbers or _', 'استخدم من 3 إلى 21 حرف إنجليزي أو رقم أو _'));
                }
                if (s.ponds.containsKey(name)) return toast(context, t(context, 'That name is taken', 'الاسم مستخدم'));
                var ok = !online;
                await sync(context, () async {
                  await api('ponds', {'name': name});
                  ok = true;
                });
                if (ok) {
                  s.change(() {
                    s.ponds[name] = '';
                    s.joined.add(name);
                  });
                }
              }),
      ])),
    );
  }
}

/// Loads the pond's posts and says whether this person moderates it.
final pondStaff = FutureProvider.autoDispose.family<bool, String>((ref, name) async {
  final s = ref.read(storeProvider);
  if (!online) return false;
  await loadPond(s, name);
  if (s.user == null) return false;
  return (await api('ponds/$name/hub') as Map)['staff'] == true;
});

class PondPage extends ConsumerWidget {
  const PondPage(this.name, {super.key});
  final String name;

  Future<void> member(BuildContext context, String action, String label) async {
    final who = await ask(context, label);
    if (who == null || who.isEmpty || !context.mounted) return;
    await sync(context, () async {
      await api('ponds/$name/members', {'username': who, 'action': action});
      if (context.mounted) toast(context, t(context, 'Done', 'تم'));
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final rules = s.ponds[name] ?? '';
    final staff = ref.watch(pondStaff(name)).valueOrNull == true;
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text('p/$name')),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        Text(rules.isEmpty ? t(context, 'No rules yet.', 'لا توجد قواعد بعد.') : rules),
        Wrap(children: [
          CupertinoButton(
              onPressed: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => PondSearch(name))),
              child: Text(t(context, 'Search this pond', 'ابحث في البركة'))),
          if (online && s.user != null)
            CupertinoButton(
                onPressed: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => PondHub(name))),
                child: Text(t(context, 'Pond hub', 'مركز البركة'))),
          if (online && s.user != null && s.joined.contains(name))
            CupertinoButton(
                onPressed: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => PondMembers(name, s.user!))),
                child: Text(t(context, 'Members', 'الأعضاء'))),
        ]),
        // Shown to moderators only; the server checks again.
        if (staff)
          Wrap(children: [
            CupertinoButton(
                child: Text(t(context, 'Mod tools', 'أدوات الإشراف')),
                onPressed: () => Navigator.of(context).push(
                    CupertinoPageRoute<void>(builder: (_) => Moderation(pond: name)))),
            CupertinoButton(
                child: Text(t(context, 'Edit rules', 'تعديل القواعد')),
                onPressed: () async {
                  final text = await ask(context, t(context, 'Rules', 'القواعد'), rules);
                  if (text == null || !context.mounted) return;
                  await sync(context, () async {
                    await api('ponds/$name/rules', {'rules': text});
                    s.change(() => s.ponds[name] = text);
                  });
                }),
            for (final a in {'ban': t(context, 'Ban', 'حظر'), 'unban': t(context, 'Unban', 'فك الحظر'), 'mod': t(context, 'Make mod', 'تعيين مشرف'), 'unmod': t(context, 'Remove mod', 'إلغاء الإشراف')}.entries)
              CupertinoButton(onPressed: () => member(context, a.key, a.value), child: Text(a.value)),
          ]),
        if (online && s.user != null && s.joined.contains(name))
          CupertinoButton(
              child: Text(t(context, 'My flair here', 'شارتي هنا')),
              onPressed: () async {
                final flair = await ask(context, t(context, 'Flair (20), empty to remove', 'الشارة (20)، فارغ للإزالة'));
                if (flair == null || !context.mounted) return;
                await sync(context, () async {
                  await api('ponds/$name/flair', {'flair': flair});
                  await reload(s);
                });
              }),
        // Pinned posts come first.
        for (final p in [
          ...s.visible.where((p) => p.pond == name && p.pinned),
          ...s.visible.where((p) => p.pond == name && !p.pinned),
        ]) ...[
          if (p.pinned)
            Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(t(context, '📌 Pinned', '📌 مثبّت'), style: const TextStyle(fontWeight: FontWeight.w700))),
          PostCard(p, key: ObjectKey(p)),
          if (staff)
            CupertinoButton(
                child: Text(p.pinned ? t(context, 'Unpin (mods)', 'إلغاء التثبيت (للمشرفين)') : t(context, 'Pin (mods)', 'تثبيت (للمشرفين)')),
                onPressed: () => sync(context, () async {
                      final on = !p.pinned;
                      await api('posts/${p.id}/pin', {'pinned': on});
                      s.change(() => p.pinned = on);
                    })),
          if (staff)
            CupertinoButton(
                child: Text(t(context, 'Remove (mods)', 'إزالة (للمشرفين)')),
                onPressed: () async {
                  final why = await ask(context, t(context, 'Reason', 'السبب'));
                  if (why == null || why.isEmpty || !context.mounted) return;
                  await sync(context, () async {
                    await api('posts/${p.id}/remove', {'reason': why});
                    s.change(() => p.removed = why);
                  });
                }),
        ],
      ])),
    );
  }
}

/// Bloop's four-step welcome, skippable.
Future<void> tour(BuildContext context) async {
  final steps = [
    t(context, 'Home: Discover and Following.', 'الرئيسية: اكتشف والمتابَعة.'),
    t(context, 'Ripple Up or Down to vote.', 'صوّت بموجة لأعلى أو لأسفل.'),
    t(context, 'Select a word to make it glow.', 'حدد كلمة لتجعلها تتوهج.'),
    t(context, 'Join a Pond that fits you.', 'انضم لمجتمع يناسبك.'),
  ];
  for (final step in steps) {
    if (!context.mounted) return;
    final next = await showCupertinoDialog<bool>(
        context: context,
        builder: (c) => CupertinoAlertDialog(title: const Text('Bloop'), content: Text(step), actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(c, false), child: Text(t(c, 'Skip', 'تخطي'))),
              CupertinoDialogAction(onPressed: () => Navigator.pop(c, true), child: Text(t(c, 'Next', 'التالي'))),
            ]));
    if (next != true) return;
  }
}

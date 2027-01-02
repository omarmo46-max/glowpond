import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'effects.dart';
import 'feed.dart';
import 'models.dart';
import 'saved.dart';
import 'api.dart';
import 'theme.dart';

const _vault = FlutterSecureStorage();

/// Saved posts, searchable and readable offline from a copy on this device.
class SavedPage extends ConsumerStatefulWidget {
  const SavedPage({super.key});
  @override
  ConsumerState<SavedPage> createState() => _SavedState();
}

class _SavedState extends ConsumerState<SavedPage> {
  var cache = <String, dynamic>{};
  var query = '';
  String? folder; // null shows everything

  Future<void> move(String id) async {
    final names = {for (final v in cache.values) if (v['folder'] != null) v['folder'] as String};
    final field = TextEditingController(text: cache[id]?['folder'] ?? '');
    final name = await showCupertinoDialog<String>(
        context: context,
        builder: (d) => CupertinoAlertDialog(
              title: Text(t(d, 'Folder', 'المجلد')),
              content: Column(children: [
                CupertinoTextField(controller: field, maxLength: 30, placeholder: t(d, 'Name, empty to remove', 'الاسم، فارغ للإزالة')),
                for (final n in names) CupertinoButton(onPressed: () => Navigator.pop(d, n), child: Text(n)),
              ]),
              actions: [
                CupertinoDialogAction(onPressed: () => Navigator.pop(d), child: Text(t(d, 'Cancel', 'إلغاء'))),
                CupertinoDialogAction(onPressed: () => Navigator.pop(d, field.text.trim()), child: Text(t(d, 'Save', 'حفظ'))),
              ],
            ));
    if (name == null || !mounted) return;
    setState(() => cache[id]?['folder'] = name.isEmpty ? null : name);
    await store();
  }
  late final String key = 'savedposts_${ref.read(storeProvider).user}';

  String idOf(Post p) => p.id ?? '${p.pond}|${p.author}|${p.text}';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      // Moves posts saved under the old shared key, once.
      await savedMessages('${ref.read(storeProvider).user}');
      final raw = await _vault.read(key: key);
      if (raw != null) cache = Map<String, dynamic>.from(jsonDecode(raw));
    } catch (e) {
      debugPrint('$e');
    }
    for (final p in ref.read(storeProvider).posts) {
      if (p.saved && p.removed == null) {
        cache[idOf(p)] = {
          'pond': p.pond, 'author': p.author, 'text': p.text,
          'spans': [for (final s in p.fx) [s.start, s.end, s.fx.name]],
          'folder': cache[idOf(p)]?['folder'],
        };
      } else {
        cache.remove(idOf(p));
      }
    }
    await store();
    if (mounted) setState(() {});
  }

  Future<void> store() async {
    try {
      await _vault.write(key: key, value: jsonEncode(cache));
    } catch (e) {
      debugPrint('$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final live = {for (final p in s.posts) idOf(p): p};
    final shown = cache.entries.where((e) =>
        live[e.key]?.saved != false &&
        !s.blocked.contains(e.value['author']) &&
        (folder == null || e.value['folder'] == folder) &&
        '${e.value['text']} ${e.value['pond']} ${e.value['author']}'.toLowerCase().contains(query.toLowerCase()));
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Saved', 'المحفوظات'))),
      child: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          CupertinoSearchTextField(
              placeholder: t(context, 'Search saved posts', 'ابحث في المحفوظات'),
              onChanged: (v) => setState(() => query = v)),
          Wrap(children: [
            for (final name in {for (final v in cache.values) if (v['folder'] != null) v['folder'] as String})
              CupertinoButton(
                  onPressed: () => setState(() => folder = folder == name ? null : name),
                  child: Text(folder == name ? '✓ $name' : '📁 $name')),
          ]),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(t(context, 'Nothing saved to show. Tap the bookmark on a post to keep it here.',
                  'لا يوجد محفوظات. اضغط علامة الحفظ على أي منشور ليظهر هنا.'), textAlign: TextAlign.center),
            ),
          for (final e in shown)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: GestureDetector(
                onTap: live[e.key] == null
                    ? null
                    : () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => PostPage(live[e.key]!))),
                child: Glass(blur: false, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('p/${e.value['pond']}  ${e.value['author']}',
                      style: const TextStyle(color: pink, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  FxText(e.value['text'], [for (final x in e.value['spans']) Span(x[0], x[1], Fx.values.byName(x[2]))]),
                  CupertinoButton(
                      padding: EdgeInsets.zero,
                      alignment: AlignmentDirectional.centerEnd,
                      onPressed: () => move(e.key),
                      child: Text(e.value['folder'] == null ? t(context, 'Add to folder', 'أضف لمجلد') : '📁 ${e.value['folder']}')),
                  CupertinoButton(
                      padding: EdgeInsets.zero,
                      alignment: AlignmentDirectional.centerEnd,
                      onPressed: () {
                        final p = live[e.key];
                        if (p != null) {
                          s.change(() => p.saved = false);
                          sync(context, () => api('posts/${p.id}/save', {'saved': false}));
                        }
                        setState(() => cache.remove(e.key));
                        store();
                      },
                      child: Text(t(context, 'Remove', 'إزالة'))),
                ])),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Every badge with how far this person is from it.
class AchievementsPage extends ConsumerWidget {
  const AchievementsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final mine = s.posts.where((p) => p.author == s.user).toList();
    final badges = [
      ('🌊', 'First Splash', 'أول رشة', mine.length, 1),
      ('✍️', 'Storyteller', 'الحكّاء', mine.length, 10),
      ('✨', 'Bright Idea', 'فكرة لامعة', mine.fold(0, (m, p) => p.total > m ? p.total : m), 100),
      ('🏅', 'Firefly Friend', 'صديق اليراعات', mine.fold(0, (n, p) => n + p.awards), 1),
      ('🐸', 'Pond Hopper', 'رحّالة البرك', s.joined.length, 3),
    ];
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Achievements', 'الإنجازات'))),
      child: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          for (final (icon, en, ar, have, goal) in badges)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Glass(blur: false, child: Row(children: [
                Opacity(opacity: have >= goal ? 1 : .35, child: Text(icon, style: const TextStyle(fontSize: 32))),
                const SizedBox(width: 16),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t(context, en, ar), style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Container(
                    height: 8,
                    color: violet.withValues(alpha: .25),
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                        widthFactor: (have / goal).clamp(0.0, 1.0),
                        child: const ColoredBox(color: teal, child: SizedBox.expand())),
                  ),
                ])),
                const SizedBox(width: 12),
                Text('${have.clamp(0, goal)}/$goal'),
              ])),
            ),
        ]),
      ),
    );
  }
}

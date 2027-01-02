import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'models.dart';
import 'theme.dart';

/// Days in a row ending today, from stored yyyy-mm-dd strings.
int streak(Set<String> days, DateTime now) {
  var n = 0;
  while (days.contains(dayKey(DateTime(now.year, now.month, now.day - n)))) {
    n++;
  }
  return n;
}

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Words that hide posts and comments for this person.
class MutedWords extends ConsumerStatefulWidget {
  const MutedWords({super.key});
  @override
  ConsumerState<MutedWords> createState() => _MutedState();
}

class _MutedState extends ConsumerState<MutedWords> {
  final input = TextEditingController();

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void add() {
    // Commas separate the saved list, so they are not part of a word.
    final word = input.text.replaceAll(',', ' ').trim().toLowerCase();
    if (word.length < 2) return;
    final s = ref.read(storeProvider);
    s.change(() => s.muted.add(word));
    input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Feed filters', 'فلاتر الرئيسية'))),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        CupertinoListTile(
            title: Text(t(context, 'Hide posts I opened', 'إخفاء المنشورات المقروءة')),
            trailing: CupertinoSwitch(
                value: s.flags.contains('hideRead'),
                onChanged: (v) => s.change(() => v ? s.flags.add('hideRead') : s.flags.remove('hideRead')))),
        CupertinoTextField(
            controller: input,
            placeholder: t(context, 'Add a word', 'أضف كلمة'),
            onSubmitted: (_) => add(),
            suffix: CupertinoButton(onPressed: add, child: Text(t(context, 'Add', 'إضافة')))),
        const SizedBox(height: 12),
        if (s.muted.isEmpty)
          Text(t(context, 'Nothing muted. Posts with a muted word disappear.', 'لا توجد كلمات. المنشور الذي يحتوي كلمة مكتومة يختفي.'),
              textAlign: TextAlign.center),
        for (final word in s.muted)
          CupertinoListTile(
              title: Text(word),
              trailing: CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () => s.change(() => s.muted.remove(word)),
                  child: Icon(CupertinoIcons.delete, semanticLabel: t(context, 'Remove', 'إزالة')))),
        const SizedBox(height: 24),
        Text(t(context, 'Mute ponds (home feed only)', 'كتم برك (من الرئيسية فقط)'),
            style: const TextStyle(fontWeight: FontWeight.w700)),
        for (final pond in s.ponds.keys)
          CupertinoListTile(
              title: Text('p/$pond'),
              trailing: CupertinoSwitch(
                  value: s.mutedPonds.contains(pond),
                  onChanged: (v) => s.change(() => v ? s.mutedPonds.add(pond) : s.mutedPonds.remove(pond)))),
      ])),
    );
  }
}

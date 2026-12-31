import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'feed.dart';
import 'models.dart';
import 'profile.dart';
import 'theme.dart';

Future<bool> _sure(BuildContext context, String title) async =>
    await showCupertinoDialog<bool>(
        context: context,
        builder: (d) => CupertinoAlertDialog(title: Text(title), actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(t(d, 'Cancel', 'إلغاء'))),
              CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(t(d, 'Yes', 'نعم'))),
            ])) ??
    false;

/// Who is in a pond. The owner can also hand it over or close it here.
class PondMembers extends StatefulWidget {
  const PondMembers(this.pond, this.me, {super.key});
  final String pond, me;
  @override
  State<PondMembers> createState() => _MembersState();
}

class _MembersState extends State<PondMembers> {
  List? people;
  var closed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> load() => sync(context, () async {
        final r = await api('ponds/${widget.pond}/members') as Map;
        if (mounted) {
          setState(() {
            people = r['members'];
            closed = r['closed'] == true;
          });
        }
      });

  Future<void> change(String title, String path, Map body) async {
    if (!await _sure(context, title) || !mounted) return;
    await sync(context, () async {
      await api('ponds/${widget.pond}/$path', body);
      await load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final owner = people?.any((m) => m['username'] == widget.me && m['role'] == 'OWNER') ?? false;
    final roles = {'OWNER': t(context, 'Owner', 'المالك'), 'MODERATOR': t(context, 'Mod', 'مشرف')};
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Members', 'الأعضاء'))),
      child: SafeArea(child: people == null
          ? const Center(child: CupertinoActivityIndicator())
          : ListView(children: [
              if (closed)
                Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(t(context, 'This pond is closed to new posts.', 'البركة مقفولة أمام المنشورات الجديدة.'), textAlign: TextAlign.center)),
              if (owner)
                CupertinoButton(
                    onPressed: () => change(
                        closed ? t(context, 'Reopen this pond?', 'إعادة فتح البركة؟') : t(context, 'Close to new posts?', 'إغلاقها أمام المنشورات الجديدة؟'),
                        'close',
                        {'closed': !closed}),
                    child: Text(closed ? t(context, 'Reopen pond', 'إعادة فتح البركة') : t(context, 'Close pond', 'إغلاق البركة'))),
              for (final m in people!)
                CupertinoListTile(
                    title: Text(m['username']),
                    subtitle: roles[m['role']] == null ? null : Text(roles[m['role']]!),
                    onTap: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => UserPage(m['username']))),
                    trailing: owner && m['username'] != widget.me
                        ? CupertinoButton(
                            padding: EdgeInsets.zero,
                            onPressed: () => change(t(context, 'Make ${m['username']} the owner?', 'نقل ملكية البركة إلى ${m['username']}؟'), 'owner', {'username': m['username']}),
                            child: Text(t(context, 'Make owner', 'نقل الملكية')))
                        : null),
            ])),
    );
  }
}

/// Searches the loaded posts of one pond, by words and period.
class PondSearch extends ConsumerStatefulWidget {
  const PondSearch(this.pond, {super.key});
  final String pond;
  @override
  ConsumerState<PondSearch> createState() => _PondSearchState();
}

class _PondSearchState extends ConsumerState<PondSearch> {
  var q = '';
  var hours = 0; // 0 is any time

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(storeProvider).visible.where((p) =>
        p.pond == widget.pond && (hours == 0 || p.age < hours) && '${p.text} ${p.author}'.toLowerCase().contains(q));
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text('p/${widget.pond}')),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        CupertinoSearchTextField(onChanged: (v) => setState(() => q = v.trim().toLowerCase())),
        const SizedBox(height: 8),
        CupertinoSlidingSegmentedControl<int>(
          groupValue: hours,
          onValueChanged: (v) => setState(() => hours = v!),
          children: {
            0: Text(t(context, 'Any time', 'أي وقت')),
            24: Text(t(context, 'Today', 'اليوم')),
            168: Text(t(context, 'Week', 'الأسبوع')),
          },
        ),
        if (list.isEmpty)
          Padding(padding: const EdgeInsets.all(32), child: Text(t(context, 'No matching posts.', 'لا توجد منشورات مطابقة.'), textAlign: TextAlign.center)),
        for (final p in list) PostCard(p, key: ObjectKey(p)),
      ])),
    );
  }
}

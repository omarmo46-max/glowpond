import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'blocked.dart';
import 'ponds.dart' show ask;
import 'theme.dart';

/// Predictions sealed until a date. Once open, people say whether they came true.
class CapsulesPage extends StatefulWidget {
  const CapsulesPage(this.me, {super.key});
  final String? me;
  @override
  State<CapsulesPage> createState() => _CapsulesState();
}

class _CapsulesState extends State<CapsulesPage> {
  List? items;
  var failed = false;

  Future<void> load() async {
    if (failed) setState(() => failed = false);
    await sync(context, () async {
      final r = await api('capsules') as List;
      if (mounted) setState(() => items = r);
    });
    if (mounted && items == null) setState(() => failed = true);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> act(String path, Map<String, dynamic> body) => sync(context, () async {
        await api(path, body);
        await load();
      });

  Future<void> create() async {
    final text = await ask(context, t(context, 'Your prediction (500)', 'توقعك (500 حرف)'));
    if (text == null || text.trim().isEmpty || !mounted) return;
    final days = await showCupertinoModalPopup<int>(
        context: context,
        builder: (c) => CupertinoActionSheet(
              title: Text(t(c, 'Open it after', 'تُفتح بعد')),
              actions: [
                for (final (n, label) in [
                  (1, t(c, 'A day', 'يوم')),
                  (7, t(c, 'A week', 'أسبوع')),
                  (30, t(c, 'A month', 'شهر')),
                  (180, t(c, 'Six months', 'ستة أشهر')),
                  (365, t(c, 'A year', 'سنة')),
                ])
                  CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, n), child: Text(label)),
              ],
              cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
            ));
    if (days == null || !mounted) return;
    await act('capsules', {'text': text.trim(), 'openAt': DateTime.now().toUtc().add(Duration(days: days)).toIso8601String()});
  }

  Widget card(BuildContext context, Map c) {
    final own = c['username'] == widget.me, open = c['open'] == true;
    final date = DateTime.parse(c['openAt']).toLocal().toString().substring(0, 10);
    return CupertinoListSection.insetGrouped(header: Text('${open ? '🔓' : '🔒'} ${c['username']} · $date'), children: [
      Padding(
          padding: const EdgeInsets.all(16),
          child: Text(c['text'] == '' ? t(context, 'Sealed until $date', 'مغلقة حتى $date') : c['text'],
              style: TextStyle(fontWeight: FontWeight.w700, color: c['text'] == '' ? CupertinoColors.systemGrey : null))),
      if (open)
        Wrap(alignment: WrapAlignment.center, children: [
          for (final (yes, label, count) in [
            (true, t(context, 'It happened', 'تحقق'), c['yes']),
            (false, t(context, 'It did not', 'لم يتحقق'), c['no']),
          ])
            CupertinoButton(
                onPressed: widget.me == null || own ? null : () => act('capsules/${c['id']}/vote', {'yes': yes}),
                child: Text('${c['mine'] == yes ? '✓ ' : ''}$label ($count)')),
        ]),
      if (widget.me != null && (own || open))
        CupertinoButton(
            onPressed: () async {
              final yes = await sure(context, own ? t(context, 'Delete this capsule?', 'حذف هذه الكبسولة؟') : t(context, 'Report this capsule?', 'الإبلاغ عن هذه الكبسولة؟'),
                  own ? t(context, 'Delete', 'حذف') : t(context, 'Report', 'إبلاغ'));
              if (yes && mounted) await act('capsules/${c['id']}/${own ? 'delete' : 'report'}', {});
            },
            child: Text(own ? t(context, 'Delete', 'حذف') : t(context, 'Report', 'إبلاغ'))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final list = items;
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
          middle: Text(t(context, 'Time capsules', 'الكبسولات الزمنية')),
          trailing: widget.me == null
              ? null
              : CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: create,
                  child: Icon(CupertinoIcons.plus_circle_fill, semanticLabel: t(context, 'New capsule', 'كبسولة جديدة')))),
      child: SafeArea(
          child: list == null
              ? Center(
                  child: failed
                      ? CupertinoButton(onPressed: load, child: Text(t(context, 'Retry', 'إعادة المحاولة')))
                      : const CupertinoActivityIndicator())
              : list.isEmpty
                  ? Center(child: Text(t(context, 'No capsules yet. Seal the first one.', 'لا توجد كبسولات بعد. أغلق أول واحدة.')))
                  : ListView(children: [for (final c in list) card(context, c as Map)])),
    );
  }
}

import 'motion.dart';
import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'community.dart';
import 'profile.dart';
import 'theme.dart';

/// "2d 5h left", or empty once the moment has passed.
String timeLeft(DateTime at, DateTime now) {
  final d = at.difference(now);
  if (d.isNegative) return '';
  return d.inDays > 0 ? '${d.inDays}d ${d.inHours % 24}h' : '${d.inHours}h ${d.inMinutes % 60}m';
}

/// [limit] matches what the server accepts for the field being edited.
Future<String?> _ask(BuildContext context, String title, [String initial = '', int limit = 2000]) {
  final field = TextEditingController(text: initial);
  return showCupertinoDialog<String>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
            title: Text(title),
            content: CupertinoTextField(controller: field, minLines: 1, maxLines: 6, maxLength: limit),
            actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(d), child: Text(t(d, 'Cancel', 'إلغاء'))),
              CupertinoDialogAction(onPressed: () => Navigator.pop(d, field.text.trim()), child: Text(t(d, 'Save', 'حفظ'))),
            ],
          ));
}

/// FAQ, next event, top members, and the moderators' own settings.
class PondHub extends StatefulWidget {
  const PondHub(this.pond, {super.key});
  final String pond;
  @override
  State<PondHub> createState() => _HubState();
}

class _HubState extends State<PondHub> {
  Map? info;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> load() => sync(context, () async {
        final r = await api('ponds/${widget.pond}/hub') as Map;
        if (mounted) setState(() => info = r);
      });

  Future<void> save(Map body) => sync(context, () async {
        await api('ponds/${widget.pond}/hub', body);
        await load();
      });

  Future<void> edit(String key, String title, [String initial = '']) async {
    final value = await _ask(context, title, initial);
    if (value == null || !mounted) return;
    if (key != 'minGlow') return save({key: value});
    // A typo must not silently reset the limit to zero.
    final n = int.tryParse(value);
    if (n == null || n < 0 || n > 100000) return toast(context, t(context, 'Enter a number from 0 to 100000', 'اكتب رقماً من 0 إلى 100000'));
    await save({key: n});
  }

  Future<void> pickNumber(String key, String title, Map<int, String> options) async {
    final value = await showCupertinoModalPopup<int>(
        context: context,
        builder: (c) => CupertinoActionSheet(
              title: Text(title),
              actions: [
                for (final e in options.entries)
                  CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, e.key), child: Text(e.value)),
              ],
              cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
            ));
    if (value != null && mounted) await save({key: value});
  }

  Future<void> addEvent() async {
    final title = await _ask(context, t(context, 'Event name, empty to remove', 'اسم الحدث، فارغ للإزالة'), '', 100);
    if (title == null || !mounted) return;
    if (title.isEmpty) return save({'eventTitle': ''});
    final days = await _ask(context, t(context, 'Starts in how many days?', 'بعد كم يوماً يبدأ؟'), '1');
    if (days == null || !mounted) return;
    final n = int.tryParse(days);
    // Say why nothing was saved.
    if (n == null || n < 1 || n > 365) return toast(context, t(context, 'Enter a number from 1 to 365', 'اكتب رقماً من 1 إلى 365'));
    await save({'eventTitle': title, 'eventAt': DateTime.now().add(Duration(days: n)).toUtc().toIso8601String()});
  }

  @override
  Widget build(BuildContext context) {
    final i = info;
    Widget section(String title, List<Widget> rows) => CupertinoListSection.insetGrouped(header: Text(title), children: rows);
    Widget text(String value) => Padding(padding: const EdgeInsets.all(16), child: Text(value));
    Widget button(String label, VoidCallback f) => CupertinoButton(onPressed: f, child: Text(label));
    final at = DateTime.tryParse('${i?['eventAt']}');
    final left = at == null ? '' : timeLeft(at, DateTime.now());
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text('p/${widget.pond}')),
      child: SafeArea(child: i == null
          // Tapping tries again when the first load failed.
          ? Center(child: CupertinoButton(onPressed: load, child: const CupertinoActivityIndicator()))
          : ListView(children: [
              if (i['restricted'] == true && i['mayPost'] != true) ...[
                text(t(context, 'Only approved members can post here. Everyone joined can comment.',
                    'النشر هنا للأعضاء الموافق عليهم فقط. التعليق متاح لكل المنضمين.')),
                if (i['asked'] == true)
                  text(t(context, 'Your request is waiting.', 'طلبك في الانتظار.'))
                else
                  button(t(context, 'Ask to post', 'اطلب النشر'), () => sync(context, () async {
                        await api('ponds/${widget.pond}/request', {});
                        await load();
                      })),
              ],
              if ((i['minAge'] ?? 13) > 13)
                text(t(context, 'Ages ${i['minAge']} and up can join and write here.', 'الانضمام والكتابة هنا من سن ${i['minAge']} فما فوق.')),
              if (left.isNotEmpty)
                section(t(context, 'Next event', 'الحدث القادم'), [text('${i['eventTitle']}\n⏳ $left')]),
              section(t(context, 'FAQ', 'أسئلة شائعة'), [
                text('${i['faq']}'.isEmpty ? t(context, 'No answers yet.', 'لا توجد إجابات بعد.') : i['faq']),
              ]),
              section(t(context, 'Top members', 'صدارة الأعضاء'), [
                if ((i['top'] as List).isEmpty) text(t(context, 'No votes yet.', 'لا توجد أصوات بعد.')),
                for (final (n, m) in (i['top'] as List).indexed)
                  CupertinoListTile(
                      leading: Text('${n + 1}'),
                      title: Text(m['username']),
                      additionalInfo: Text('Glow ${m['glow']}'),
                      onTap: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => UserPage(m['username'])))),
              ]),
              if (i['staff'] == true)
                section(t(context, 'Moderators only', 'للمشرفين فقط'), [
                  text('${i['modNotes']}'.isEmpty ? t(context, 'No notes.', 'لا توجد ملاحظات.') : i['modNotes']),
                  button(t(context, 'Approval queue', 'طابور الموافقة'),
                      () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => ApprovalQueue(widget.pond)))),
                  button(t(context, 'Edit notes', 'تعديل الملاحظات'), () => edit('modNotes', t(context, 'Notes', 'ملاحظات'), i['modNotes'])),
                  button(t(context, 'Edit FAQ', 'تعديل الأسئلة الشائعة'), () => edit('faq', 'FAQ', i['faq'])),
                  button('${t(context, 'Minimum Glow to post', 'أقل توهج للنشر')}: ${i['minGlow']}',
                      () => edit('minGlow', t(context, 'Minimum Glow', 'أقل توهج'), '${i['minGlow']}')),
                ]),
              // Who gets in and who may speak, kept apart from content tools.
              if (i['staff'] == true)
                section(t(context, 'Access and members', 'الدخول والأعضاء'), [
                  button(i['calm'] == true ? t(context, 'Calm mode: on', 'الوضع الهادئ: مفعّل') : t(context, 'Calm mode: off', 'الوضع الهادئ: متوقف'),
                      () => save({'calm': i['calm'] != true})),
                  button(t(context, 'Set event', 'حدد حدثاً'), addEvent),
                  button(t(context, 'Invite someone', 'ادعُ شخصاً'), () async {
                    final name = await _ask(context, t(context, 'Username', 'اسم المستخدم'), '', 20);
                    if (name == null || name.trim().isEmpty || !context.mounted) return;
                    await sync(context, () async {
                      await api('ponds/${widget.pond}/invite', {'username': name.trim()});
                      if (context.mounted) toast(context, t(context, 'Invite sent', 'تم إرسال الدعوة'));
                    });
                  }),
                  button(i['private'] == true ? t(context, 'Make the pond public', 'اجعل البركة عامة') : t(context, 'Make the pond private', 'اجعل البركة خاصة'),
                      () => save({'private': i['private'] != true})),
                  button(i['restricted'] == true ? t(context, 'Let everyone post', 'افتح النشر للكل') : t(context, 'Approved members only', 'النشر للموافق عليهم فقط'),
                      () => save({'restricted': i['restricted'] != true})),
                  for (final name in i['requests'] as List? ?? const [])
                    CupertinoListTile(
                        title: Text('$name'),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          for (final yes in [true, false])
                            CupertinoButton(
                                padding: const EdgeInsets.all(8),
                                onPressed: () => sync(context, () async {
                                      await api('ponds/${widget.pond}/requests', {'username': name, 'approve': yes});
                                      await load();
                                    }),
                                child: Icon(yes ? CupertinoIcons.check_mark_circled : CupertinoIcons.xmark_circle,
                                    semanticLabel: yes ? t(context, 'Approve', 'موافقة') : t(context, 'Decline', 'رفض'))),
                        ])),
                  button('${t(context, 'Hide new scores', 'إخفاء الأصوات الجديدة')}: ${i['hideScoreHours']}h',
                      () => pickNumber('hideScoreHours', t(context, 'Hide scores for', 'إخفاء الأصوات لمدة'), {
                            0: t(context, 'Off', 'إيقاف'), 1: t(context, '1 hour', 'ساعة'),
                            6: t(context, '6 hours', '6 ساعات'), 24: t(context, '1 day', 'يوم'),
                          })),
                  button('${t(context, 'Minimum age', 'أقل سن')}: ${i['minAge']}',
                      () => pickNumber('minAge', t(context, 'Minimum age', 'أقل سن'), {13: '13+', 16: '16+', 18: '18+'})),
                ]),
            ])),
    );
  }
}

/// Stops new inbox notices for a while.
Future<void> pauseNotices(BuildContext context) async {
  final hours = await showCupertinoModalPopup<int>(
      context: context,
      builder: (c) => CupertinoActionSheet(
            title: Text(t(c, 'Pause notifications', 'إيقاف الإشعارات مؤقتاً')),
            message: Text(t(c, 'Nothing new is added to your inbox during the pause.', 'لن يضاف جديد إلى الوارد أثناء الإيقاف.')),
            actions: [
              for (final e in {
                1: t(c, '1 hour', 'ساعة'),
                8: t(c, '8 hours', '8 ساعات'),
                24: t(c, '1 day', 'يوم'),
                0: t(c, 'Resume now', 'تشغيل الآن'),
              }.entries)
                CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, e.key), child: Text(e.value)),
            ],
            cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
          ));
  if (hours == null || !context.mounted) return;
  await sync(context, () => api('me/pause-notices', {'hours': hours}));
}

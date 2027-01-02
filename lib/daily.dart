import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'theme.dart';

/// The topic of day [number]. Everyone sees the same one on the same day.
String dailyTopic(BuildContext context, int number) {
  final topics = [
    t(context, 'A small thing that made you smile today', 'شيء صغير جعلك تبتسم اليوم'),
    t(context, 'Advice you wish you had heard earlier', 'نصيحة تمنيت لو سمعتها مبكراً'),
    t(context, 'What are you learning right now?', 'ماذا تتعلم هذه الأيام؟'),
    t(context, 'The best thing you ate this week', 'أفضل ما أكلت هذا الأسبوع'),
    t(context, 'An opinion you changed, and why', 'رأي غيّرته، ولماذا'),
    t(context, 'A place you would visit again', 'مكان تود زيارته مرة أخرى'),
    t(context, 'A habit that improved your day', 'عادة حسّنت يومك'),
    t(context, 'Recommend one book, film or game', 'رشّح كتاباً أو فيلماً أو لعبة واحدة'),
  ];
  return topics[number % topics.length];
}

class DailyPage extends StatefulWidget {
  const DailyPage(this.me, {super.key});
  final String? me;
  @override
  State<DailyPage> createState() => _DailyState();
}

class _DailyState extends State<DailyPage> {
  final input = TextEditingController();
  Map? day;
  var busy = false, failed = false;

  Future<void> load() async {
    if (failed) setState(() => failed = false);
    await sync(context, () async {
      final r = await api('daily') as Map;
      if (mounted) setState(() => day = r);
    });
    if (mounted && day == null) setState(() => failed = true);
  }

  Future<void> send(String text) async {
    setState(() => busy = true);
    await sync(context, () async {
      await api('daily', {'text': text});
      input.clear();
      await load();
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> report(String name, String text) async {
    if (!await sure(context, t(context, 'Report this reply?', 'الإبلاغ عن هذا الرد؟'), t(context, 'Report', 'إبلاغ')) || !mounted) return;
    await sync(context, () => api('users/$name/report', {'reason': 'daily: ${text.length > 150 ? text.substring(0, 150) : text}'}));
  }

  @override
  Widget build(BuildContext context) {
    final d = day;
    final left = d == null ? 0 : DateTime.parse(d['endsAt']).difference(DateTime.now()).inHours;
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Topic of the day', 'موضوع اليوم'))),
      child: SafeArea(
          child: d == null
              ? Center(
                  child: failed
                      ? CupertinoButton(onPressed: load, child: Text(t(context, 'Retry', 'إعادة المحاولة')))
                      : const CupertinoActivityIndicator())
              : ListView(padding: const EdgeInsets.all(16), children: [
                  Text(dailyTopic(context, d['number']), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                  Text(t(context, 'Replies disappear in $left h', 'تختفي الردود بعد $left ساعة'),
                      style: const TextStyle(color: CupertinoColors.systemGrey)),
                  const SizedBox(height: 12),
                  if (widget.me != null) ...[
                    CupertinoTextField(controller: input, maxLength: 300, minLines: 1, maxLines: 4, placeholder: t(context, 'Your reply', 'ردك')),
                    CupertinoButton(
                        onPressed: busy
                            ? null
                            : () {
                                if (input.text.trim().isNotEmpty) send(input.text.trim());
                              },
                        child: Text(t(context, 'Send', 'إرسال'))),
                  ],
                  for (final r in d['replies'] as List)
                    CupertinoListTile(
                        title: Text(r['username'], style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(r['text'], maxLines: 8),
                        trailing: widget.me == null
                            ? null
                            : CupertinoButton(
                                padding: EdgeInsets.zero,
                                onPressed: () => r['username'] == widget.me ? send('') : report(r['username'], r['text']),
                                child: Icon(r['username'] == widget.me ? CupertinoIcons.trash : CupertinoIcons.flag, size: 18,
                                    semanticLabel: r['username'] == widget.me ? t(context, 'Delete', 'حذف') : t(context, 'Report', 'إبلاغ')))),
                ])),
    );
  }
}

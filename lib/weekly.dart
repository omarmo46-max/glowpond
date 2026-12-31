import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'theme.dart';

/// The last seven days: what you did, and the busiest posts in your ponds.
class WeekPage extends StatefulWidget {
  const WeekPage({super.key});
  @override
  State<WeekPage> createState() => _WeekState();
}

class _WeekState extends State<WeekPage> {
  late Future<dynamic> week = api('me/week');

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Your week', 'ملخص أسبوعك'))),
        child: SafeArea(
          child: FutureBuilder(
            future: week,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CupertinoActivityIndicator());
              }
              if (snap.hasError) {
                return Center(
                  child: CupertinoButton(
                      onPressed: () => setState(() {
                            week = api('me/week');
                          }),
                      child: Text(t(context, 'Could not load. Sign in, check your connection, then tap to retry.',
                          'تعذر التحميل. سجّل الدخول وتأكد من الاتصال ثم اضغط للمحاولة.'), textAlign: TextAlign.center)),
                );
              }
              final data = snap.data as Map;
              return ListView(padding: const EdgeInsets.all(16), children: [
                Glass(blur: false, child: Row(children: [
                  for (final (n, label) in [
                    (data['posts'], t(context, 'Posts', 'منشوراتك')),
                    (data['comments'], t(context, 'Comments', 'تعليقاتك')),
                    (data['replies'], t(context, 'Replies to you', 'ردود عليك')),
                  ])
                    Expanded(child: Column(children: [
                      Text('$n', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: teal)),
                      Text(label, textAlign: TextAlign.center),
                    ])),
                ])),
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Text(t(context, 'Busiest in your ponds', 'الأكثر نقاشاً في بركك'),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                ),
                if ((data['top'] as List).isEmpty)
                  Text(t(context, 'A quiet week. Start the first splash.', 'أسبوع هادئ. ابدأ أول رشة.')),
                for (final p in data['top'])
                  CupertinoListTile(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    title: Text(p['text'], maxLines: 2),
                    subtitle: Text('p/${p['pondId']}  ${p['author']['username']}'),
                    additionalInfo: Text('💬 ${p['_count']['comments']}'),
                  ),
              ]);
            },
          ),
        ),
      );
}

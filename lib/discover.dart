import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'bloop.dart';
import 'feed.dart';
import 'models.dart';
import 'theme.dart';

DateTime postedAt(Post p, DateTime now) => p.at ?? now.subtract(Duration(hours: p.age));

/// Posts from the last [days] days, best first. Hidden scores count as neutral.
List<Post> bestOf(Iterable<Post> posts, int days, DateTime now) {
  final from = now.subtract(Duration(days: days));
  return posts.where((p) => postedAt(p, now).isAfter(from)).toList()..sort((a, b) => b.weight.compareTo(a.weight));
}

bool isQuestion(String text) => text.contains('?') || text.contains('؟');

bool _today(DateTime d, DateTime now) => d.year == now.year && d.month == now.month && d.day == now.day;

Iterable<Comment> _flat(Iterable<Comment> list) sync* {
  for (final c in list) {
    yield c;
    yield* _flat(c.replies);
  }
}

void _open(BuildContext context, Widget page) =>
    Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(builder: (_) => page));

Widget _page(String title, List<Widget> children) => CupertinoPageScaffold(
    navigationBar: CupertinoNavigationBar(middle: Text(title)),
    child: SafeArea(child: ListView(children: children)));

Widget _list(BuildContext context, List<Post> posts) => Column(children: [
      if (posts.isEmpty) ...[
        const SizedBox(height: 32),
        const Bloop(mood: Mood.sleepy),
        Text(t(context, 'Nothing here yet.', 'لا شيء هنا بعد.')),
      ],
      for (final p in posts.take(30))
        CupertinoListTile(
            title: Text(p.text, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Text('p/${p.pond} · ${p.author}${p.scoreHidden ? '' : ' · ${p.total}'}'),
            trailing: const CupertinoListTileChevron(),
            onTap: () => _open(context, PostPage(p))),
    ]);

/// The rows added to the explore page.
class DiscoverSection extends ConsumerWidget {
  const DiscoverSection({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget row(String en, String ar, IconData icon, Widget page) => CupertinoListTile(
        leading: Icon(icon),
        title: Text(t(context, en, ar)),
        trailing: const CupertinoListTileChevron(),
        onTap: () => _open(context, page));
    Widget posts(String en, String ar, List<Post> Function(Store s) pick) => Consumer(
        builder: (c, ref, _) => _page(t(c, en, ar), [_list(c, pick(ref.watch(storeProvider)))]));
    return CupertinoListSection.insetGrouped(children: [
      row('Best of the day, week, month', 'أفضل اليوم والأسبوع والشهر', CupertinoIcons.star_fill, const _Best()),
      row('For you', 'مقترح لك', CupertinoIcons.heart_fill, posts('For you', 'مقترح لك', (s) {
        final list = s.visible.where((p) => s.joined.contains(p.pond) && !s.read.contains(p.id) && p.author != s.user);
        return list.toList()..sort((a, b) => b.weight.compareTo(a.weight));
      })),
      row('Open questions', 'أسئلة تنتظرك', CupertinoIcons.question_circle_fill,
          posts('Open questions', 'أسئلة تنتظرك', (s) => bestOf(s.visible.where((p) => isQuestion(p.text)), 30, DateTime.now()))),
      row('Photos and videos', 'صور وفيديو', CupertinoIcons.photo_fill, posts('Photos and videos', 'صور وفيديو',
          (s) => s.visible.where((p) => p.image != null || p.video != null || p.images.isNotEmpty).toList())),
      row('Polls', 'الاستطلاعات', CupertinoIcons.chart_pie_fill,
          posts('Polls', 'الاستطلاعات', (s) => s.visible.where((p) => p.poll.isNotEmpty).toList())),
      row('My posts', 'منشوراتي', CupertinoIcons.person_fill,
          posts('My posts', 'منشوراتي', (s) => s.visible.where((p) => p.author == s.user).toList())),
      row('My week', 'حصاد أسبوعي', CupertinoIcons.calendar, const _Week()),
      row('Pond ranking', 'ترتيب البرك', CupertinoIcons.rosette, const _PondRank()),
      row('Daily challenges', 'تحديات اليوم', CupertinoIcons.flag_fill, const _Daily()),
      row('Pond quiz', 'اختبار البركة', CupertinoIcons.lightbulb_fill, const _Quiz()),
    ]);
  }
}

class _Best extends ConsumerStatefulWidget {
  const _Best();
  @override
  ConsumerState<_Best> createState() => _BestState();
}

class _BestState extends ConsumerState<_Best> {
  var days = 1;
  @override
  Widget build(BuildContext context) => _page(t(context, 'Best of', 'الأفضل'), [
        Padding(
          padding: const EdgeInsets.all(12),
          child: CupertinoSlidingSegmentedControl<int>(
            groupValue: days,
            onValueChanged: (v) => setState(() => days = v!),
            children: {
              1: Text(t(context, 'Day', 'اليوم')),
              7: Text(t(context, 'Week', 'الأسبوع')),
              30: Text(t(context, 'Month', 'الشهر')),
            },
          ),
        ),
        _list(context, bestOf(ref.watch(storeProvider).visible, days, DateTime.now())),
      ]);
}

class _Week extends ConsumerWidget {
  const _Week();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final now = DateTime.now();
    final mine = bestOf(s.visible.where((p) => p.author == s.user), 7, now);
    final replies = [for (final p in s.visible) ..._flat(p.comments)]
        .where((c) => c.author == s.user && now.difference(c.at).inDays < 7)
        .length;
    return _page(t(context, 'My week', 'حصاد أسبوعي'), [
      CupertinoListTile(title: Text(t(context, 'Posts', 'منشورات')), additionalInfo: Text('${mine.length}')),
      CupertinoListTile(title: Text(t(context, 'Comments', 'تعليقات')), additionalInfo: Text('$replies')),
      CupertinoListTile(
          title: Text(t(context, 'Glow on these posts', 'التوهج على منشوراتك')),
          additionalInfo: Text('${mine.fold(0, (sum, p) => sum + p.total)}')),
      if (mine.isNotEmpty) _list(context, [mine.first]),
    ]);
  }
}

class _PondRank extends ConsumerWidget {
  const _PondRank();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final score = <String, double>{};
    for (final p in bestOf(ref.watch(storeProvider).visible, 7, DateTime.now())) {
      score[p.pond] = (score[p.pond] ?? 0) + p.weight;
    }
    final list = score.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return _page(t(context, 'Ponds this week', 'برك الأسبوع'), [
      if (list.isEmpty) _list(context, const []),
      for (final (i, e) in list.indexed)
        CupertinoListTile(
            leading: Text('${i + 1}'), title: Text('p/${e.key}'), additionalInfo: Text('${e.value.round()}')),
    ]);
  }
}

class _Daily extends ConsumerWidget {
  const _Daily();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final now = DateTime.now();
    final posted = s.visible.any((p) => p.author == s.user && _today(postedAt(p, now), now));
    final commented = s.visible.any((p) => _flat(p.comments).any((c) => c.author == s.user && _today(c.at, now)));
    final tasks = [
      (t(context, 'Share a post today', 'انشر منشوراً اليوم'), posted),
      (t(context, 'Reply to someone today', 'علّق على أحد اليوم'), commented),
      (t(context, 'Join three ponds', 'انضم لثلاث برك'), s.joined.length >= 3),
    ];
    final done = tasks.where((e) => e.$2).length;
    return _page(t(context, 'Daily challenges', 'تحديات اليوم'), [
      Center(child: Bloop(mood: done == tasks.length ? Mood.party : Mood.happy, size: 140)),
      Text('$done/${tasks.length}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 28)),
      for (final (label, ok) in tasks)
        CupertinoListTile(
            title: Text(label),
            trailing: Icon(ok ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle, color: ok ? teal : null)),
    ]);
  }
}

class _Quiz extends StatefulWidget {
  const _Quiz();
  @override
  State<_Quiz> createState() => _QuizState();
}

class _QuizState extends State<_Quiz> {
  var at = 0, score = 0;
  int? picked;

  @override
  Widget build(BuildContext context) {
    // Question, answers, index of the right one.
    final questions = [
      (t(context, 'What is a community called here?', 'ما اسم المجتمع هنا؟'), ['Pond', 'Room', 'Club'], 0),
      (t(context, 'Who is the mascot?', 'من التميمة؟'), ['Ribbo', 'Bloop', 'Glow'], 1),
      (t(context, 'What is your reputation called?', 'ما اسم السمعة؟'), ['Karma', 'Stars', 'Glow'], 2),
      (t(context, 'Someone breaks the rules. You:', 'شخص خالف القواعد، ماذا تفعل؟'),
          [t(context, 'Report it', 'أبلّغ عنه'), t(context, 'Insult them', 'أشتمه'), t(context, 'Spam back', 'أرد بسبام')], 0),
    ];
    final title = t(context, 'Pond quiz', 'اختبار البركة');
    if (at >= questions.length) {
      return _page(title, [
        const SizedBox(height: 32),
        const Center(child: Bloop(mood: Mood.party, size: 180)),
        Text('$score/${questions.length}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 40)),
        CupertinoButton(
            onPressed: () => setState(() {
                  at = score = 0;
                  picked = null;
                }),
            child: Text(t(context, 'Play again', 'العب مرة أخرى'))),
      ]);
    }
    final (question, answers, right) = questions[at];
    return _page(title, [
      Padding(padding: const EdgeInsets.all(20), child: Text(question, style: const TextStyle(fontSize: 22))),
      for (final (i, answer) in answers.indexed)
        CupertinoListTile(
            title: Text(answer),
            trailing: picked == null || (i != right && i != picked)
                ? null
                : Icon(i == right ? CupertinoIcons.checkmark_alt : CupertinoIcons.xmark,
                    color: i == right ? teal : pink),
            onTap: picked != null
                ? null
                : () => setState(() {
                      picked = i;
                      if (i == right) score++;
                    })),
      if (picked != null)
        CupertinoButton.filled(
            onPressed: () => setState(() {
                  at++;
                  picked = null;
                }),
            child: Text(t(context, 'Next', 'التالي'))),
    ]);
  }
}

import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'smart.dart';
import 'browse.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'bloop.dart';
import 'feed.dart';
import 'info.dart';
import 'models.dart';
import 'ponds.dart';
import 'profile.dart';
import 'progress.dart';
import 'session.dart';
import 'theme.dart';
import 'tools.dart' show Tools;

class SignUp extends ConsumerStatefulWidget {
  const SignUp({super.key});
  @override
  ConsumerState<SignUp> createState() => _SignUpState();
}

class _SignUpState extends ConsumerState<SignUp> {
  var name = '', email = '', password = '';
  DateTime? birth;
  var agreed = false;
  final picks = <String>{};
  final nameBox = TextEditingController();
  var ideas = <String>[];

  @override
  void dispose() {
    nameBox.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final taken = {'mossy', 'luna', 'ribbit', 'you', 'admin'}.contains(name);
    final valid = RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(name) && !taken;
    final oldEnough = birth != null && !birth!.isAfter(DateTime(now.year - 13, now.month, now.day));
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Join the pond', 'انضم للبركة'))),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
        const Center(child: Bloop(mood: Mood.party)),
        CupertinoTextField(
            placeholder: t(context, 'Username', 'اسم المستخدم'),
            controller: nameBox,
            onChanged: (v) => setState(() {
                  name = v.trim().toLowerCase();
                  ideas = [];
                })),
        if (online && name.length >= 3)
          CupertinoButton(
              onPressed: () => sync(context, () async {
                    final r = await api('auth/names', {'name': name}) as Map;
                    if (mounted) setState(() => ideas = List<String>.from(r['names']));
                  }),
              child: Text(t(context, 'Suggest free names', 'اقترح أسماء متاحة'))),
        Wrap(children: [
          for (final idea in ideas)
            CupertinoButton(
                onPressed: () => setState(() => nameBox.text = name = idea), child: Text(idea)),
        ]),
        if (name.isNotEmpty)
          Text(valid ? t(context, 'Available', 'متاح') : taken
              ? '${t(context, 'Taken. Try', 'مستخدَم. جرّب')} ${name}_glow'
              : t(context, '3-20 letters, numbers or _', 'من 3 إلى 20 حرفاً إنجليزياً أو رقماً أو _')),
        if (online) ...[
          CupertinoTextField(placeholder: 'Email', onChanged: (v) => email = v.trim()),
          CupertinoTextField(placeholder: 'Password (8+)', obscureText: true, onChanged: (v) => password = v),
          CupertinoButton(
              onPressed: () => Navigator.of(context).push(
                  CupertinoPageRoute<void>(builder: (_) => const ForgotPassword())),
              child: Text(t(context, 'Forgot password?', 'نسيت كلمة المرور؟'))),
          CupertinoButton(
              onPressed: () => Navigator.of(context).push(
                  CupertinoPageRoute(builder: (_) => Account(ref.read(storeProvider)))),
              child: Text(t(context, 'I have an account', 'لدي حساب'))),
        ],
        const SizedBox(height: 16),
        Text(t(context, 'Birthday', 'تاريخ الميلاد')),
        SizedBox(height: 130, child: CupertinoDatePicker(
            mode: CupertinoDatePickerMode.date, maximumDate: now, initialDateTime: now,
            onDateTimeChanged: (d) => setState(() => birth = d))),
        Row(children: [
          CupertinoSwitch(value: agreed, onChanged: (v) => setState(() => agreed = v)),
          const SizedBox(width: 8),
          Expanded(child: Text(t(context, 'I will be kind, post no spam, and share nothing illegal.',
              'سأكون لطيفاً، بلا سبام ولا محتوى غير قانوني.'))),
        ]),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          CupertinoButton(
              onPressed: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => const InfoPage.rules())),
              child: Text(t(context, 'Read the rules', 'اقرأ القواعد'))),
          CupertinoButton(
              onPressed: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => const InfoPage.privacy())),
              child: Text(t(context, 'Privacy', 'الخصوصية'))),
        ]),
        const SizedBox(height: 16),
        Text(t(context, 'Pick at least 3 interests', 'اختر 3 اهتمامات على الأقل')),
        Wrap(children: [
          for (final i in ['gaming', 'food', 'cats', 'anime', 'music', 'tech'])
            CupertinoButton(
                onPressed: () => setState(() => picks.contains(i) ? picks.remove(i) : picks.add(i)),
                child: Text(picks.contains(i) ? '✓ $i' : i)),
        ]),
        CupertinoButton.filled(
          onPressed: valid && oldEnough && agreed && picks.length >= 3
              ? () async {
                  final s = ref.read(storeProvider);
                  if (online) {
                    var ok = false;
                    await sync(context, () async {
                      await signIn('auth/register', {'username': name, 'email': email, 'password': password,
                          'birthDate': birth!.toIso8601String()}, s);
                      // The account exists now; a failed join must not strand the person here.
                      for (final p in picks) {
                        try {
                          await api('ponds/$p/join', {});
                        } catch (e) {
                          debugPrint('$e');
                        }
                      }
                      ok = true;
                    });
                    if (!ok || !context.mounted) return;
                  }
                  s.change(() {
                    s.user = name;
                    s.joined.addAll(picks);
                  });
                  if (online) {
                    // Can be skipped; the same page stays available in Settings.
                    Navigator.of(context).pushReplacement(
                        CupertinoPageRoute<void>(builder: (_) => VerifyEmail(s)));
                  } else {
                    Navigator.pop(context);
                  }
                }
              : null,
          child: Text(t(context, 'Dive in', 'اغطس')),
        ),
      ])),
    );
  }
}

class Profile extends ConsumerWidget {
  const Profile({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final mine = s.posts.where((p) => p.author == s.user).toList();
    return CupertinoPageScaffold(
      child: CustomScrollView(slivers: [
        CupertinoSliverNavigationBar(largeTitle: Text(s.user ?? t(context, 'Guest', 'زائر'))),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
          sliver: SliverList.list(children: [
            if (s.user != null) Progress(s) else const Center(child: Bloop()),
            if (s.user == null)
              CupertinoButton.filled(
                  onPressed: () => Navigator.of(context, rootNavigator: true)
                      .push(CupertinoPageRoute(builder: (_) => const SignUp())),
                  child: Text(t(context, 'Sign up', 'سجّل'))),
            for (final p in mine) PostCard(p),
          ]),
        ),
      ]),
    );
  }
}

class Search extends ConsumerStatefulWidget {
  const Search({super.key});
  @override
  ConsumerState<Search> createState() => _SearchState();
}

class _SearchState extends ConsumerState<Search> {
  var q = '';
  String? pond;
  DateTime? from, to;
  Timer? wait;

  String get dates => '${from == null ? '' : '&from=${from!.toUtc().toIso8601String()}'}'
      // The last day counts in full.
      '${to == null ? '' : '&to=${DateTime(to!.year, to!.month, to!.day, 23, 59, 59, 999).toUtc().toIso8601String()}'}';

  bool inDates(Post p) {
    final at = p.at ?? DateTime.now().subtract(Duration(hours: p.age));
    return (from == null || !at.isBefore(from!)) && (to == null || at.isBefore(DateTime(to!.year, to!.month, to!.day + 1)));
  }

  Future<void> pickDate(bool start) async {
    final now = DateTime.now();
    final first = start ? DateTime(2020) : from ?? DateTime(2020);
    final last = start ? to ?? now : now;
    var chosen = (start ? from : to) ?? last;
    final ok = await showCupertinoModalPopup<bool>(
        context: context,
        builder: (c) => Container(
              height: 300,
              color: CupertinoTheme.of(c).scaffoldBackgroundColor,
              child: SafeArea(top: false, child: Column(children: [
                CupertinoButton(onPressed: () => Navigator.pop(c, true), child: Text(t(c, 'Done', 'تم'))),
                Expanded(child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.date,
                    initialDateTime: chosen,
                    minimumDate: first,
                    maximumDate: last,
                    onDateTimeChanged: (d) => chosen = d)),
              ])),
            ));
    if (ok != true || !mounted) return;
    final day = DateTime(chosen.year, chosen.month, chosen.day);
    setState(() => start ? from = day : to = day);
    ask();
  }
  Map? remote; // server results for the current words
  var kind = 0; // 0 all, 1 posts, 2 ponds, 3 people
  final box = TextEditingController();
  static final recent = <String>[]; // kept until the app closes

  void remember(String words) {
    if (words.length < 2) return;
    recent..remove(words)..insert(0, words);
    if (recent.length > 8) recent.removeLast();
  }

  /// Asks the server shortly after typing stops, and ignores late answers.
  void ask() {
    wait?.cancel();
    setState(() => remote = null);
    if (!online || q.length < 2) return;
    wait = Timer(const Duration(milliseconds: 400), () => sync(context, () async {
          final words = q, where = pond, range = dates;
          final r = await api('search?q=${Uri.encodeQueryComponent(words)}${where == null ? '' : '&pond=$where'}$range') as Map;
          if (mounted && words == q && where == pond && range == dates) setState(() => remote = r);
        }));
  }

  @override
  void dispose() {
    wait?.cancel();
    box.dispose();
    super.dispose();
  }

  void open(Widget page) =>
      Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(builder: (_) => page));

  List<Widget> serverResults() {
    final r = remote;
    if (r == null) return [if (q.length >= 2) const Padding(padding: EdgeInsets.all(24), child: CupertinoActivityIndicator())];
    final s = ref.read(storeProvider);
    final posts = (r['posts'] as List).where((p) => !s.blocked.contains(p['author'])).toList();
    return [
      for (final String name in kind == 0 || kind == 2 ? r['ponds'] : const [])
        CupertinoListTile(title: Text('p/$name'), trailing: const CupertinoListTileChevron(), onTap: () => open(PondPage(name))),
      for (final String name in kind == 0 || kind == 3 ? r['users'] : const [])
        if (!s.blocked.contains(name))
          CupertinoListTile(title: Text(name), trailing: const CupertinoListTileChevron(), onTap: () => open(UserPage(name))),
      for (final p in kind <= 1 ? posts : const [])
        CupertinoListTile(
            title: Text(p['text']),
            subtitle: Text('p/${p['pond']} · ${p['author']}'),
            onTap: () => sync(context, () async {
                  final post = await fetchPost(s, p['id']);
                  if (mounted) open(PostPage(post));
                })),
      if ((kind == 1 && posts.isEmpty) || (kind == 2 && (r['ponds'] as List).isEmpty) || (kind == 3 && (r['users'] as List).isEmpty) ||
          (kind == 0 && posts.isEmpty && (r['ponds'] as List).isEmpty && (r['users'] as List).isEmpty))
        const Center(child: Bloop(mood: Mood.surprised)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final found = ref.watch(storeProvider).visible.where(
        (p) => q.isNotEmpty && inDates(p) && (pond == null || p.pond == pond) && '${p.text} ${p.pond} ${p.author}'.toLowerCase().contains(q));
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Search', 'بحث'))),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        CupertinoSearchTextField(
            controller: box,
            onSubmitted: (v) => setState(() => remember(v.trim().toLowerCase())),
            onChanged: (v) {
              q = v.trim().toLowerCase();
              ask();
              setState(() {});
            }),
        // Commas separate the stored list, so they are not saved.
        if (q.length >= 2 && !ref.watch(storeProvider).searches.contains(q.replaceAll(',', ' ')))
          CupertinoButton(
              onPressed: () {
                final s = ref.read(storeProvider);
                s.change(() => s.searches.add(q.replaceAll(',', ' ')));
              },
              child: Text(t(context, 'Save this search', 'احفظ هذا البحث'))),
        if (q.isEmpty && ref.watch(storeProvider).searches.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 4),
              child: Text(t(context, 'Saved searches', 'عمليات البحث المحفوظة'), style: const TextStyle(fontWeight: FontWeight.w700))),
        if (q.isEmpty)
          for (final words in ref.watch(storeProvider).searches)
            CupertinoListTile(
                title: Text(words),
                leading: const Icon(CupertinoIcons.bookmark),
                onTap: () {
                  box.text = q = words;
                  ask();
                  setState(() {});
                },
                trailing: CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      final s = ref.read(storeProvider);
                      s.change(() => s.searches.remove(words));
                    },
                    child: const Icon(CupertinoIcons.delete, semanticLabel: 'Remove'))),
        if (didYouMean(q, [...ref.watch(storeProvider).ponds.keys, for (final e in trendingTags(ref.watch(storeProvider).visible)) e.key])
            case final guess?)
          CupertinoButton(
              onPressed: () {
                box.text = q = guess;
                ask();
                setState(() {});
              },
              child: Text(t(context, 'Did you mean $guess?', 'هل تقصد $guess؟'))),
        if (q.isNotEmpty)
          Wrap(children: [
            for (final pond in ref.watch(storeProvider).ponds.keys.where((p) => p.toLowerCase().startsWith(q)).take(4))
              CupertinoButton(onPressed: () => open(PondPage(pond)), child: Text('p/$pond')),
            for (final e in trendingTags(ref.watch(storeProvider).visible)
                .where((e) => e.key.startsWith(q.replaceFirst('#', '')))
                .take(4))
              CupertinoButton(
                  onPressed: () => open(PostList('#${e.key}', (p) => hashtags(p.text).contains(e.key))),
                  child: Text('#${e.key}')),
          ]),
        if (q.isEmpty)
          CupertinoListTile(
              leading: const Icon(CupertinoIcons.compass_fill),
              title: Text(t(context, 'Explore and tools', 'استكشاف وأدوات')),
              trailing: const CupertinoListTileChevron(),
              onTap: () => Navigator.of(context, rootNavigator: true)
                  .push(CupertinoPageRoute<void>(builder: (_) => const Tools()))),
        if (q.isEmpty && recent.isNotEmpty)
          Wrap(children: [
            for (final words in recent)
              CupertinoButton(
                  padding: const EdgeInsets.all(8),
                  onPressed: () {
                    box.text = words;
                    q = words;
                    ask();
                  },
                  child: Text('↺ $words')),
          ]),
        if (online && q.length >= 2)
          CupertinoSlidingSegmentedControl<int>(
            groupValue: kind,
            onValueChanged: (v) => setState(() => kind = v!),
            children: {
              0: Text(t(context, 'All', 'الكل')), 1: Text(t(context, 'Posts', 'منشورات')),
              2: Text(t(context, 'Ponds', 'برك')), 3: Text(t(context, 'People', 'أشخاص')),
            },
          ),
        Wrap(children: [
          for (final name in ref.watch(storeProvider).ponds.keys)
            CupertinoButton(
                padding: const EdgeInsets.all(8),
                onPressed: () {
                  pond = pond == name ? null : name;
                  ask();
                },
                child: Text('${pond == name ? '✓ ' : ''}p/$name')),
        ]),
        if (q.isNotEmpty)
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final start in [true, false])
              CupertinoButton(
                  padding: const EdgeInsets.all(8),
                  onPressed: () => pickDate(start),
                  child: Text('${start ? t(context, 'From', 'من') : t(context, 'To', 'إلى')}: '
                      '${(start ? from : to)?.toString().substring(0, 10) ?? t(context, 'any', 'أي وقت')}')),
            if (from != null || to != null)
              CupertinoButton(
                  padding: const EdgeInsets.all(8),
                  onPressed: () {
                    setState(() => from = to = null);
                    ask();
                  },
                  child: Text(t(context, 'Clear dates', 'مسح التاريخ'))),
          ]),
        if (online)
          ...serverResults()
        else ...[
          for (final p in found) PostCard(p, key: ObjectKey(p)),
          if (q.isNotEmpty && found.isEmpty) const Center(child: Bloop(mood: Mood.surprised)),
        ],
      ])),
    );
  }
}

/// Two steps on one page: ask for a code by email, then set a new password.
class ForgotPassword extends ConsumerStatefulWidget {
  const ForgotPassword({super.key});
  @override
  ConsumerState<ForgotPassword> createState() => _ForgotState();
}

class _ForgotState extends ConsumerState<ForgotPassword> {
  final email = TextEditingController(), code = TextEditingController(), password = TextEditingController(), totp = TextEditingController();
  var sent = false, busy = false;

  @override
  void dispose() {
    email.dispose();
    code.dispose();
    password.dispose();
    totp.dispose();
    super.dispose();
  }

  Future<void> next() async {
    setState(() => busy = true);
    await sync(context, () async {
      if (!sent) {
        await api('auth/forgot', {'email': email.text.trim()});
        if (mounted) setState(() => sent = true);
      } else {
        await signIn('auth/reset', {'email': email.text.trim(), 'code': code.text.trim(), 'password': password.text, 'totp': totp.text.trim()},
            ref.read(storeProvider));
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      }
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Reset password', 'استعادة كلمة المرور'))),
        child: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
          CupertinoTextField(controller: email, placeholder: 'Email', enabled: !sent, keyboardType: TextInputType.emailAddress),
          if (sent) ...[
            const SizedBox(height: 8),
            Text(t(context, 'If this email has an account, a code is on its way.', 'إذا كان لهذا البريد حساب فالرمز في الطريق.')),
            const SizedBox(height: 8),
            CupertinoTextField(controller: code, placeholder: t(context, '6-digit code', 'الرمز (6 أرقام)'), keyboardType: TextInputType.number),
            const SizedBox(height: 12),
            CupertinoTextField(controller: password, obscureText: true, placeholder: t(context, 'New password (8+)', 'كلمة المرور الجديدة (8+)')),
            CupertinoTextField(controller: totp, placeholder: t(context, 'Two-factor code (if on)', 'رمز التحقق بخطوتين (إن كان مفعّلاً)')),
          ],
          const SizedBox(height: 16),
          CupertinoButton.filled(
              onPressed: busy ? null : next,
              child: Text(sent ? t(context, 'Save password', 'حفظ كلمة المرور') : t(context, 'Send code', 'أرسل الرمز'))),
        ])),
      );
}

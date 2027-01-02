import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'smart.dart';
import 'browse.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'bloop.dart';
import 'fields.dart';
import 'login.dart';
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
          CupertinoTextField(placeholder: t(context, 'Email', 'البريد الإلكتروني'), keyboardType: TextInputType.emailAddress, autocorrect: false, onChanged: (v) => email = v.trim()),
          PasswordField(placeholder: t(context, 'Password (8+)', 'كلمة المرور (8+)'), onChanged: (v) => password = v),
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
          CupertinoTextField(controller: email, placeholder: t(context, 'Email', 'البريد الإلكتروني'), enabled: !sent, keyboardType: TextInputType.emailAddress),
          if (sent) ...[
            const SizedBox(height: 8),
            Text(t(context, 'If this email has an account, a code is on its way.', 'إذا كان لهذا البريد حساب فالرمز في الطريق.')),
            const SizedBox(height: 8),
            CupertinoTextField(controller: code, placeholder: t(context, '6-digit code', 'الرمز (6 أرقام)'), keyboardType: TextInputType.number),
            const SizedBox(height: 12),
            PasswordField(controller: password, placeholder: t(context, 'New password (8+)', 'كلمة المرور الجديدة (8+)')),
            CupertinoTextField(controller: totp, placeholder: t(context, 'Two-factor code (if on)', 'رمز التحقق بخطوتين (إن كان مفعّلاً)')),
          ],
          const SizedBox(height: 16),
          CupertinoButton.filled(
              onPressed: busy ? null : next,
              child: Text(sent ? t(context, 'Save password', 'حفظ كلمة المرور') : t(context, 'Send code', 'أرسل الرمز'))),
        ])),
      );
}

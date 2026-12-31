import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'account.dart';
import 'api.dart';
import 'bloop.dart';
import 'models.dart';
import 'motion.dart';
import 'theme.dart';

const _clientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
const _serverId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

const _bloopId = Object(); // Expando keys cannot be strings.

bool get _googleWorksHere =>
    kIsWeb || const {TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS}.contains(defaultTargetPlatform);

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => page));

class Welcome extends ConsumerStatefulWidget {
  const Welcome({super.key});
  @override
  ConsumerState<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends ConsumerState<Welcome> {
  var busy = false;

  Future<void> google() async {
    if (!online || (_clientId.isEmpty && _serverId.isEmpty)) {
      toast(context, t(context, 'Google sign-in is not set up yet', 'دخول جوجل لم يتم إعداده بعد'));
      return;
    }
    setState(() => busy = true);
    try {
      final account = await GoogleSignIn(
        clientId: _clientId.isEmpty ? null : _clientId,
        serverClientId: _serverId.isEmpty ? null : _serverId,
        scopes: const ['email'],
      ).signIn();
      final idToken = (await account?.authentication)?.idToken;
      if (idToken == null || !mounted) return;
      final r = await api('auth/google', {'idToken': idToken});
      if (!mounted) return;
      if (r['needsProfile'] == true) {
        _open(context, _FinishGoogle(idToken));
      } else {
        await signIn('auth/google', {'idToken': idToken}, ref.read(storeProvider));
      }
    } catch (e) {
      debugPrint('$e');
      if (mounted) toast(context, t(context, 'Sign-in failed. Try again.', 'فشل الدخول. حاول مرة أخرى.'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => CupertinoTheme(
        // The night photo needs light text even in light mode.
        data: CupertinoTheme.of(context).copyWith(brightness: Brightness.dark),
        child: DecoratedBox(
        decoration: const BoxDecoration(color: navy,
            image: DecorationImage(image: AssetImage('assets/art/pond.webp'), fit: BoxFit.cover)),
        child: CupertinoPageScaffold(
        backgroundColor: const Color(0x55000000),
        child: SafeArea(child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
            const Appear(_bloopId, child: Center(child: Bloop(size: 180))),
            const Text('Glowpond', textAlign: TextAlign.center, style: TextStyle(color: CupertinoColors.white, fontSize: 36, fontWeight: FontWeight.w800)),
            Text(t(context, 'Jump in. The water glows.', 'اقفز، فالماء يتوهج.'), textAlign: TextAlign.center, style: const TextStyle(color: CupertinoColors.white)),
            const SizedBox(height: 28),
            if (_googleWorksHere) ...[
              CupertinoButton(
                  color: CupertinoColors.white,
                  onPressed: busy ? null : google,
                  child: busy
                      ? const CupertinoActivityIndicator()
                      : Text(t(context, 'Continue with Google', 'المتابعة بحساب جوجل'), style: const TextStyle(color: navy))),
              const SizedBox(height: 12),
            ],
            CupertinoButton.filled(
                onPressed: () => _open(context, const SignUp()),
                child: Text(t(context, 'Sign up with email', 'إنشاء حساب بالإيميل'))),
            if (online)
              CupertinoButton(
                  onPressed: () => _open(context, Account(ref.read(storeProvider))),
                  child: Text(t(context, 'I have an account', 'لدي حساب'))),
          ]),
        ))),
      )));
}

/// A new Google account still needs a username, a birthday and the rules.
class _FinishGoogle extends ConsumerStatefulWidget {
  const _FinishGoogle(this.idToken);
  final String idToken;
  @override
  ConsumerState<_FinishGoogle> createState() => _FinishState();
}

class _FinishState extends ConsumerState<_FinishGoogle> {
  var name = '';
  DateTime? birth;
  var agreed = false;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final ready = agreed &&
        RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(name) &&
        birth != null &&
        !birth!.isAfter(DateTime(now.year - 13, now.month, now.day));
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Almost there', 'خطوة أخيرة'))),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
        CupertinoTextField(
            placeholder: t(context, 'Username', 'اسم المستخدم'),
            onChanged: (v) => setState(() => name = v.trim().toLowerCase())),
        const SizedBox(height: 16),
        Text(t(context, 'Birthday', 'تاريخ الميلاد')),
        SizedBox(height: 140, child: CupertinoDatePicker(
            mode: CupertinoDatePickerMode.date, maximumDate: now, initialDateTime: now,
            onDateTimeChanged: (d) => setState(() => birth = d))),
        Row(children: [
          CupertinoSwitch(value: agreed, onChanged: (v) => setState(() => agreed = v)),
          const SizedBox(width: 8),
          Expanded(child: Text(t(context, 'I will be kind, post no spam, and share nothing illegal.',
              'سأكون لطيفاً، بلا سبام ولا محتوى غير قانوني.'))),
        ]),
        const SizedBox(height: 16),
        CupertinoButton.filled(
          onPressed: ready
              ? () async {
                  try {
                    await signIn('auth/google', {'idToken': widget.idToken, 'username': name,
                        'birthDate': birth!.toIso8601String()}, ref.read(storeProvider));
                    if (context.mounted) Navigator.pop(context);
                  } catch (e) {
                    debugPrint('$e');
                    if (context.mounted) toast(context, t(context, 'Try another username', 'جرّب اسماً آخر'));
                  }
                }
              : null,
          child: Text(t(context, 'Dive in', 'اغطس')),
        ),
      ])),
    );
  }
}

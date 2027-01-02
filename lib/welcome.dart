import 'login.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'account.dart';
import 'api.dart';
import 'bloop.dart';
import 'models.dart';
import 'motion.dart';
import 'theme.dart';

const _clientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
const _serverId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

const _bloopId = Object(); // Expando keys cannot be strings.

bool get googleWorksHere =>
    kIsWeb || const {TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS}.contains(defaultTargetPlatform);

bool get appleWorksHere =>
    !kIsWeb && const {TargetPlatform.iOS, TargetPlatform.macOS}.contains(defaultTargetPlatform);

/// Signs in with a provider token and asks for the two-step code when the account has one.
Future<void> _social(BuildContext context, String path, Map<String, dynamic> body, Store store) async {
  try {
    await signIn(path, body, store);
  } catch (e) {
    if (!'$e'.contains('two-factor') || !context.mounted) rethrow;
    var code = '';
    final ok = await showCupertinoDialog<bool>(
        context: context,
        builder: (c) => CupertinoAlertDialog(
              title: Text(t(c, 'Two-step code', 'رمز التحقق بخطوتين')),
              content: CupertinoTextField(autofocus: true, onChanged: (v) => code = v),
              actions: [
                CupertinoDialogAction(onPressed: () => Navigator.pop(c, false), child: Text(t(c, 'Cancel', 'إلغاء'))),
                CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(c, true), child: Text(t(c, 'Continue', 'متابعة'))),
              ],
            ));
    if (ok == true) await signIn(path, {...body, 'totp': code}, store);
  }
}

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => page));

/// Opens Google's sheet; null when the person closes it or it is not set up.
Future<String?> googleToken() async {
  if (_clientId.isEmpty && _serverId.isEmpty) return null;
  final account = await GoogleSignIn(
    clientId: _clientId.isEmpty ? null : _clientId,
    serverClientId: _serverId.isEmpty ? null : _serverId,
    scopes: const ['email'],
  ).signIn();
  return (await account?.authentication)?.idToken;
}

Future<String?> appleToken() async =>
    (await SignInWithApple.getAppleIDCredential(scopes: [AppleIDAuthorizationScopes.email])).identityToken;

class Welcome extends ConsumerStatefulWidget {
  const Welcome({super.key});
  @override
  ConsumerState<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends ConsumerState<Welcome> {
  var busy = false;

  /// Runs a provider's sheet, then signs in or asks for the missing profile.
  Future<void> provider(String path, Future<String?> Function() token) async {
    if (!online) {
      toast(context, t(context, 'This needs the server', 'هذا يحتاج تشغيل السيرفر'));
      return;
    }
    setState(() => busy = true);
    try {
      final idToken = await token();
      if (idToken == null || !mounted) return;
      final store = ref.read(storeProvider);
      try {
        final r = await api(path, {'idToken': idToken});
        if (!mounted) return;
        if (r['needsProfile'] == true) {
          _open(context, _FinishSocial(path, idToken));
          return;
        }
      } catch (e) {
        if (!'$e'.contains('two-factor')) rethrow;
      }
      if (mounted) await _social(context, path, {'idToken': idToken}, store);
    } catch (e) {
      debugPrint('$e');
      if (mounted) toast(context, t(context, 'Sign-in failed. Try again.', 'فشل الدخول. حاول مرة أخرى.'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> google() async {
    if (_clientId.isEmpty && _serverId.isEmpty) {
      toast(context, t(context, 'Google sign-in is not set up yet', 'لم يتم إعداد تسجيل الدخول بحساب Google بعد'));
      return;
    }
    await provider('auth/google', googleToken);
  }

  Future<void> apple() => provider('auth/apple', appleToken);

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
            if (googleWorksHere) ...[
              CupertinoButton(
                  color: CupertinoColors.white,
                  onPressed: busy ? null : google,
                  child: busy
                      ? const CupertinoActivityIndicator()
                      : Text(t(context, 'Continue with Google', 'المتابعة بحساب Google'), style: const TextStyle(color: navy))),
              const SizedBox(height: 12),
            ],
            if (appleWorksHere) ...[
              SignInWithAppleButton(
                  text: t(context, 'Continue with Apple', 'المتابعة بحساب Apple'),
                  style: SignInWithAppleButtonStyle.white,
                  onPressed: () {
                    if (!busy) apple();
                  }),
              const SizedBox(height: 12),
            ],
            CupertinoButton.filled(
                onPressed: () => _open(context, const SignUp()),
                child: Text(t(context, 'Sign up with email', 'إنشاء حساب بالبريد الإلكتروني'))),
            if (online)
              CupertinoButton(
                  onPressed: () => _open(context, Account(ref.read(storeProvider))),
                  child: Text(t(context, 'I have an account', 'لدي حساب'))),
          ]),
        ))),
      )));
}

/// A new Google or Apple account still needs a username, a birthday and the rules.
class _FinishSocial extends ConsumerStatefulWidget {
  const _FinishSocial(this.path, this.idToken);
  final String path;
  final String idToken;
  @override
  ConsumerState<_FinishSocial> createState() => _FinishState();
}

class _FinishState extends ConsumerState<_FinishSocial> {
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
                    await _social(context, widget.path, {'idToken': widget.idToken, 'username': name,
                        'birthDate': birth!.toIso8601String()}, ref.read(storeProvider));
                    if (context.mounted) Navigator.pop(context);
                  } catch (e) {
                    debugPrint('$e');
                    if (context.mounted) toast(context, errorText(context, e)); // A taken name, age or network: say which.
                  }
                }
              : null,
          child: Text(t(context, 'Dive in', 'اغطس')),
        ),
      ])),
    );
  }
}

/// A short celebration right after signing in. A tap skips it.
class Celebrate extends StatelessWidget {
  const Celebrate(this.user, {super.key, required this.onDone});
  final String user;
  final VoidCallback onDone;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onDone,
        child: DecoratedBox(
          decoration: const BoxDecoration(color: navy,
              image: DecorationImage(image: AssetImage('assets/art/pond.webp'), fit: BoxFit.cover)),
          child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const BloopArt('party', size: 260),
            const SizedBox(height: 16),
            DefaultTextStyle(
              style: const TextStyle(color: CupertinoColors.white, fontSize: 26, fontWeight: FontWeight.w800),
              child: Text(t(context, 'Welcome to the pond, $user!', 'أهلاً بك في البركة يا $user!'), textAlign: TextAlign.center),
            ),
          ])),
        ),
      );
}

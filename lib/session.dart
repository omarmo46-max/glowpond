import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'api.dart';
import 'confirm.dart';
import 'models.dart';
import 'theme.dart';

Future<void> exportData(BuildContext context) => sync(context, () async {
      final data = await api('account/export');
      await Clipboard.setData(ClipboardData(text: const JsonEncoder.withIndent('  ').convert(data)));
      if (context.mounted) await _info(context, t(context, 'Your data was copied.', 'تم نسخ بياناتك.'));
    });

Future<void> deleteAccount(BuildContext context, Store s) async {
  final title = t(context, 'Delete account?', 'حذف الحساب؟');
  final message = t(context, 'It is deleted after 14 days. Log in before then to keep it.',
      'يُحذف بعد 14 يوماً. سجّل الدخول قبلها للاحتفاظ به.');
  final action = t(context, 'Delete', 'حذف');
  if (!online) {
    final ok = await showCupertinoDialog<bool>(
        context: context,
        builder: (c) => CupertinoAlertDialog(title: Text(title), content: Text(message), actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(c, false), child: Text(t(c, 'Cancel', 'إلغاء'))),
              CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(c, true), child: Text(action)),
            ]));
    if (ok == true) await signOut(s);
    return;
  }
  final proof = await askProof(context, title: title, message: message, action: action, destructive: true);
  if (proof == null || !context.mounted) return;
  var done = false;
  await sync(context, () async {
    await api('account/delete', proof);
    done = true;
  });
  if (done) await signOut(s);
}

Future<void> _info(BuildContext context, String text) => showCupertinoDialog<void>(
    context: context,
    builder: (c) => CupertinoAlertDialog(content: Text(text), actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(c), child: const Text('OK'))
        ]));

class ChangePassword extends StatefulWidget {
  const ChangePassword({super.key});
  @override
  State<ChangePassword> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends State<ChangePassword> {
  final current = TextEditingController(), next = TextEditingController();
  var busy = false;

  @override
  void dispose() {
    current.dispose();
    next.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (next.text.length < 8) {
      await _info(context, t(context, 'Use at least 8 characters.', 'استخدم 8 أحرف على الأقل.'));
      return;
    }
    setState(() => busy = true);
    var ok = false;
    await sync(context, () async {
      await changePassword(current.text, next.text);
      ok = true;
    });
    if (!mounted) return;
    setState(() => busy = false);
    if (!ok) return;
    await _info(context, t(context, 'Password changed. Other devices were signed out.', 'تم تغيير كلمة المرور وتسجيل خروج الأجهزة الأخرى.'));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Change password', 'تغيير كلمة المرور'))),
        child: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
          CupertinoTextField(controller: current, obscureText: true, placeholder: t(context, 'Current password', 'كلمة المرور الحالية')),
          const SizedBox(height: 12),
          CupertinoTextField(controller: next, obscureText: true, placeholder: t(context, 'New password (8+)', 'كلمة المرور الجديدة (8+)')),
          const SizedBox(height: 16),
          CupertinoButton.filled(onPressed: busy ? null : save, child: Text(t(context, 'Save', 'حفظ'))),
        ])),
      );
}

class VerifyEmail extends StatefulWidget {
  const VerifyEmail(this.store, {super.key});
  final Store store;
  @override
  State<VerifyEmail> createState() => _VerifyEmailState();
}

class _VerifyEmailState extends State<VerifyEmail> {
  final code = TextEditingController();
  var busy = false;

  Future<void> send() => sync(context, () => api('account/verify/send', {}));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => send());
  }

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> confirm() async {
    setState(() => busy = true);
    var ok = false;
    await sync(context, () async {
      await api('account/verify', {'code': code.text.trim()});
      ok = true;
    });
    if (!mounted) return;
    setState(() => busy = false);
    if (!ok) return;
    widget.store.change(() => widget.store.verified = true);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Verify email', 'تأكيد البريد الإلكتروني'))),
        child: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
          Text(t(context, 'We sent a 6-digit code to your email.', 'أرسلنا رمزاً من 6 أرقام إلى بريدك الإلكتروني.')),
          const SizedBox(height: 12),
          CupertinoTextField(controller: code, keyboardType: TextInputType.number,
              placeholder: t(context, '6-digit code', 'الرمز (6 أرقام)')),
          const SizedBox(height: 16),
          CupertinoButton.filled(onPressed: busy ? null : confirm, child: Text(t(context, 'Confirm', 'تأكيد'))),
          CupertinoButton(onPressed: send, child: Text(t(context, 'Send again', 'أرسل مرة أخرى'))),
        ])),
      );
}

/// Confirms it is the owner, pauses the account, then signs out.
Future<void> pauseAccount(BuildContext context, Store s) async {
  final proof = await askProof(context,
      title: t(context, 'Pause your account?', 'إيقاف حسابك مؤقتاً؟'),
      message: t(context, 'Your profile and posts are hidden until you sign in again.',
          'تختفي صفحتك ومنشوراتك حتى تسجل الدخول مرة أخرى.'),
      action: t(context, 'Pause', 'إيقاف'));
  if (proof == null || !context.mounted) return;
  await sync(context, () async {
    await api('account/pause', proof);
    await signOut(s);
  });
}

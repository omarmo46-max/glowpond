import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'confirm.dart';
import 'motion.dart';
import 'theme.dart';

/// Changes the account email. The new one has to be verified again.
class ChangeEmail extends StatefulWidget {
  const ChangeEmail({super.key});
  @override
  State<ChangeEmail> createState() => _State();
}

class _State extends State<ChangeEmail> {
  final email = TextEditingController();
  var busy = false;
  String? error;

  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final next = email.text.trim();
    final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(next);
    setState(() => error = valid ? null : t(context, 'Enter a valid email.', 'أدخل بريداً إلكترونياً صحيحاً.'));
    if (!valid) return;
    final proof = await askProof(context,
        title: t(context, 'Confirm it is you', 'أكّد إنك صاحب الحساب'), action: t(context, 'Save', 'حفظ'));
    if (proof == null || !mounted) return;
    setState(() => busy = true);
    await sync(context, () async {
      await api('account/email', {'email': next, ...proof});
      if (!mounted) return;
      toast(context, t(context, 'Email changed. Verify it from Settings.', 'تم تغيير البريد الإلكتروني. أكّده من الإعدادات.'));
      Navigator.pop(context);
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Change email', 'تغيير البريد الإلكتروني'))),
        child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
          CupertinoTextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              placeholder: t(context, 'New email', 'البريد الإلكتروني الجديد')),
          if (error != null)
            Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(error!, style: const TextStyle(color: CupertinoColors.systemRed))),
          const SizedBox(height: 12),
          CupertinoButton.filled(
              onPressed: busy ? null : save,
              child: busy ? const CupertinoActivityIndicator() : Text(t(context, 'Save', 'حفظ'))),
        ])),
      );
}

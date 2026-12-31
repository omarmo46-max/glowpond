import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'motion.dart';
import 'theme.dart';

/// Changes the password; the server signs every other device out.
class ChangePassword extends StatefulWidget {
  const ChangePassword({super.key});
  @override
  State<ChangePassword> createState() => _State();
}

class _State extends State<ChangePassword> {
  final current = TextEditingController(), next = TextEditingController(), again = TextEditingController();
  var busy = false;
  String? error;

  @override
  void dispose() {
    current.dispose();
    next.dispose();
    again.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final problem = next.text.length < 8
        ? t(context, 'Use at least 8 characters.', 'استخدم 8 أحرف على الأقل.')
        : next.text != again.text
            ? t(context, 'The new passwords do not match.', 'كلمتا المرور غير متطابقتين.')
            : null;
    setState(() => error = problem);
    if (problem != null) return;
    setState(() => busy = true);
    await sync(context, () async {
      await changePassword(current.text, next.text);
      if (!mounted) return;
      toast(context, t(context, 'Password changed.', 'تم تغيير كلمة المرور.'));
      Navigator.pop(context);
    });
    if (mounted) setState(() => busy = false);
  }

  Widget field(TextEditingController c, String hint) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CupertinoTextField(controller: c, obscureText: true, maxLength: 128, placeholder: hint));

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Change password', 'تغيير كلمة المرور'))),
        child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
          field(current, t(context, 'Current password', 'كلمة المرور الحالية')),
          field(next, t(context, 'New password', 'كلمة المرور الجديدة')),
          field(again, t(context, 'Repeat the new password', 'أعد كتابة الجديدة')),
          if (error != null)
            Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(error!, style: const TextStyle(color: CupertinoColors.systemRed))),
          CupertinoButton.filled(
              onPressed: busy ? null : save,
              child: busy ? const CupertinoActivityIndicator() : Text(t(context, 'Save', 'حفظ'))),
        ])),
      );
}

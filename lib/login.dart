import 'package:flutter/cupertino.dart';
import 'account.dart';
import 'api.dart';
import 'fields.dart';
import 'models.dart';
import 'theme.dart';

class Account extends StatefulWidget {
  const Account(this.store, {super.key});
  final Store store;
  @override
  State<Account> createState() => _AccountState();
}

class _AccountState extends State<Account> {
  final email = TextEditingController(), password = TextEditingController(), code = TextEditingController();
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Log in', 'تسجيل الدخول'))),
        child: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
          CupertinoTextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              placeholder: t(context, 'Email', 'البريد الإلكتروني')),
          const SizedBox(height: 12),
          PasswordField(controller: password, placeholder: t(context, 'Password', 'كلمة المرور')),
          const SizedBox(height: 12),
          // Without this, accounts with two-step sign-in cannot log in at all.
          CupertinoTextField(controller: code, placeholder: t(context, 'Two-factor code (if on)', 'رمز التحقق بخطوتين (إن كان مفعّلاً)')),
          CupertinoButton(
              onPressed: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => const ForgotPassword())),
              child: Text(t(context, 'Forgot password?', 'نسيت كلمة المرور؟'))),
          const SizedBox(height: 16),
          CupertinoButton.filled(
              onPressed: () => sync(context, () async {
                    await signIn('auth/login', {'email': email.text.trim(), 'password': password.text, 'totp': code.text.trim()}, widget.store);
                    if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                  }),
              child: Text(t(context, 'Log in', 'تسجيل الدخول'))),
        ])),
      );
}

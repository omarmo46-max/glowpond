import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'confirm.dart';
import 'theme.dart';

class TwoFactorPage extends StatefulWidget {
  const TwoFactorPage({super.key});
  @override
  State<TwoFactorPage> createState() => _TwoFactorState();
}

class _TwoFactorState extends State<TwoFactorPage> {
  final code = TextEditingController();
  bool? on;
  var left = 0;
  String? secret, url;
  var codes = <String>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> load() => sync(context, () async {
        final r = await api('account/2fa');
        if (mounted) {
          setState(() {
            on = r['on'];
            left = r['recoveryLeft'] ?? 0;
          });
        }
      });

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> renew() => sync(context, () async {
        final proof = await askProof(context,
            title: t(context, 'Make new recovery codes?', 'هل تريد إنشاء رموز استرداد جديدة؟'), action: t(context, 'Continue', 'متابعة'));
        if (proof == null) return;
        final r = await api('account/2fa/recovery', {...proof, 'code': code.text.trim()});
        codes = List<String>.from(r['codes']);
        code.clear();
        if (mounted) setState(() {});
      });

  Future<void> next() => sync(context, () async {
        if (on == true) {
          final proof = await askProof(context,
              title: t(context, 'Turn off two-factor?', 'إيقاف التحقق بخطوتين؟'), action: t(context, 'Turn off', 'إيقاف'), destructive: true);
          if (proof == null) return;
          await api('account/2fa/disable', {...proof, 'code': code.text.trim()});
          on = false;
        } else if (secret == null) {
          final proof = await askProof(context,
              title: t(context, 'Confirm it is you', 'أكّد أنك صاحب الحساب'), action: t(context, 'Continue', 'متابعة'));
          if (proof == null) return;
          final r = await api('account/2fa/setup', proof);
          secret = r['secret'];
          url = r['url'];
        } else {
          final r = await api('account/2fa/enable', {'code': code.text.trim()});
          codes = List<String>.from(r['codes']);
          on = true;
          secret = null;
        }
        code.clear();
        if (mounted) setState(() {});
      });

  @override
  Widget build(BuildContext context) {
    Widget field(TextEditingController c, String hint) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: CupertinoTextField(controller: c, placeholder: hint));
    final otp = t(context, 'Code', 'الرمز');
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Two-factor sign-in', 'التحقق بخطوتين'))),
      child: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (on == null)
            CupertinoButton(onPressed: load, child: Text(t(context, 'Load', 'تحميل')))
          else if (codes.isNotEmpty) ...[
            Text(t(context, 'Save these recovery codes somewhere safe. Each works once and they are not shown again.',
                'احفظ رموز الاسترداد في مكان آمن. كل رمز يعمل مرة واحدة ولن تظهر مجدداً.')),
            const SizedBox(height: 12),
            Text(codes.join('\n'), textDirection: TextDirection.ltr, textAlign: TextAlign.center),
            CupertinoButton(
                onPressed: () => Clipboard.setData(ClipboardData(text: codes.join('\n'))),
                child: Text(t(context, 'Copy codes', 'نسخ الرموز'))),
          ] else ...[
            Text(on!
                ? t(context, 'Two-factor sign-in is on. Enter a code to turn it off.',
                    'التحقق بخطوتين مفعّل. أدخل رمزاً لإيقافه.')
                : secret == null
                    ? t(context, 'Add a second step using an authenticator app.', 'أضف خطوة ثانية باستخدام تطبيق مصادقة.')
                    : t(context, 'Add this key to your authenticator app, then enter the 6-digit code.',
                        'أضف هذا المفتاح إلى تطبيق المصادقة ثم أدخل الرمز المكون من 6 أرقام.')),
            if (secret != null) ...[
              const SizedBox(height: 12),
              Text(secret!, textDirection: TextDirection.ltr, textAlign: TextAlign.center),
              CupertinoButton(
                  onPressed: () => Clipboard.setData(ClipboardData(text: secret!)),
                  child: Text(t(context, 'Copy key', 'نسخ المفتاح'))),
              CupertinoButton(
                  onPressed: () => sync(context, () async => launchUrl(Uri.parse(url!))),
                  child: Text(t(context, 'Open authenticator', 'فتح تطبيق المصادقة'))),
            ],
            if (on! || secret != null) field(code, otp),
            const SizedBox(height: 16),
            CupertinoButton.filled(
                onPressed: next,
                child: Text(on! ? t(context, 'Turn off', 'إيقاف') : t(context, 'Continue', 'متابعة'))),
            if (on!) ...[
              const SizedBox(height: 16),
              Text(t(context, 'Recovery codes left: $left. Old codes stop working when you make new ones.',
                  'رموز الاسترداد المتبقية: $left. تتوقف الرموز القديمة عند إنشاء رموز جديدة.')),
              CupertinoButton(onPressed: renew, child: Text(t(context, 'New recovery codes', 'رموز استرداد جديدة'))),
            ],
          ],
        ]),
      ),
    );
  }
}

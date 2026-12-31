import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'api.dart';
import 'motion.dart';
import 'theme.dart';
import 'welcome.dart';

/// Shows which providers can sign in to this account, to link or unlink them.
class LinkedAccounts extends StatefulWidget {
  const LinkedAccounts({super.key});
  @override
  State<LinkedAccounts> createState() => _LinkedState();
}

class _LinkedState extends State<LinkedAccounts> {
  Map? links;
  var failed = false, busy = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => failed = false);
    try {
      final r = await api('links') as Map;
      if (mounted) setState(() => links = r);
    } catch (e) {
      debugPrint('$e');
      if (mounted) setState(() => failed = true);
    }
  }

  Future<String?> askPassword() async {
    var value = '';
    final ok = await showCupertinoDialog<bool>(
        context: context,
        builder: (c) => CupertinoAlertDialog(
              title: Text(t(c, 'Your password', 'كلمة المرور')),
              content: CupertinoTextField(obscureText: true, autofocus: true, onChanged: (v) => value = v),
              actions: [
                CupertinoDialogAction(onPressed: () => Navigator.pop(c, false), child: Text(t(c, 'Cancel', 'إلغاء'))),
                CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(c, true), child: Text(t(c, 'Continue', 'متابعة'))),
              ],
            ));
    return ok == true && value.isNotEmpty ? value : null;
  }

  Future<void> change(String provider, bool linked) async {
    final password = await askPassword();
    if (password == null || !mounted) return;
    setState(() => busy = true);
    try {
      Map r;
      if (linked) {
        r = await api('links/$provider/unlink', {'password': password}) as Map;
      } else {
        final token = await (provider == 'google' ? googleToken() : appleToken());
        if (token == null) return;
        r = await api('links/$provider', {'password': password, 'idToken': token}) as Map;
      }
      if (mounted) setState(() => links = r);
    } catch (e) {
      debugPrint('$e');
      if (mounted) {
        toast(context, t(context, 'Not changed. Check your password.', 'لم يتغير. تأكد من كلمة المرور.'));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget row(String provider, String name) {
    final linked = links![provider] == true;
    // Unlinking works anywhere; linking needs a platform with the provider's sheet.
    final canLink = provider == 'google' ? googleWorksHere : appleWorksHere;
    return CupertinoListTile(
        title: Text(name),
        subtitle: Text(linked ? t(context, 'Linked', 'مربوط') : t(context, 'Not linked', 'غير مربوط')),
        trailing: busy
            ? const CupertinoActivityIndicator()
            : CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: linked || canLink ? () => change(provider, linked) : null,
                child: Text(linked ? t(context, 'Unlink', 'فصل') : t(context, 'Link', 'ربط'))));
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Linked accounts', 'الحسابات المربوطة'))),
        child: SafeArea(child: failed
            ? Center(child: CupertinoButton(onPressed: load, child: Text(t(context, 'Try again', 'حاول مرة أخرى'))))
            : links == null
                ? const Center(child: CupertinoActivityIndicator())
                : ListView(children: [
                    row('google', 'Google'),
                    row('apple', 'Apple'),
                    Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(t(context, 'Signed up with Google or Apple? Use "Forgot password" to get a password first.',
                            'سجلت بجوجل أو Apple؟ استخدم "نسيت كلمة المرور" أولاً لتحصل على كلمة مرور.'))),
                  ])),
      );
}

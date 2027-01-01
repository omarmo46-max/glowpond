import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'info.dart';
import 'theme.dart';

/// Asks a signed-in person to accept the current rules and privacy text once.
class ConsentGate extends StatefulWidget {
  const ConsentGate({super.key, required this.child, required this.onDecline});
  final Widget child;
  final Future<void> Function() onDecline;
  @override
  State<ConsentGate> createState() => _ConsentState();
}

class _ConsentState extends State<ConsentGate> {
  int? version; // set while an answer is needed

  @override
  void initState() {
    super.initState();
    if (online) check();
  }

  Future<void> check() async {
    try {
      final r = await api('me/consent') as Map;
      if (mounted && r['needed'] == true) setState(() => version = r['version']);
    } catch (e) {
      debugPrint('$e'); // Offline: ask on the next start.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (version == null) return widget.child;
    Widget open(String label, Widget page) => CupertinoButton(
        onPressed: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => page)), child: Text(label));
    return CupertinoPageScaffold(
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(24), children: [
        Text(t(context, 'Before you continue', 'قبل المتابعة'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Text(t(context, 'Please read the rules and the privacy text.', 'اقرأ القواعد وسياسة الخصوصية.'), textAlign: TextAlign.center),
        open(t(context, 'Rules', 'القواعد'), const InfoPage.rules()),
        open(t(context, 'Privacy', 'الخصوصية'), const InfoPage.privacy()),
        CupertinoButton.filled(
            onPressed: () => sync(context, () async {
                  await api('me/consent', {'version': version});
                  if (mounted) setState(() => version = null);
                }),
            child: Text(t(context, 'I agree', 'أوافق'))),
        CupertinoButton(onPressed: widget.onDecline, child: Text(t(context, 'Sign out', 'تسجيل الخروج'))),
      ])),
    );
  }
}

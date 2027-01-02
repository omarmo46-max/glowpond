import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'blocked.dart';
import 'theme.dart';

String _day(String value) => DateTime.parse(value).toLocal().toString().substring(0, 16);

/// Loads one answer from the server, with a retry when it fails.
abstract class _LoadState<T extends StatefulWidget> extends State<T> {
  dynamic data;
  var failed = false;
  String get path;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> load() async {
    if (mounted) setState(() => failed = false);
    await sync(context, () async {
      final r = await api(path);
      if (mounted) setState(() => data = r);
    });
    if (mounted && data == null) setState(() => failed = true);
  }

  Widget page(String title, List<Widget> Function() rows) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(title)),
        child: SafeArea(
            child: failed
                ? Center(child: CupertinoButton(onPressed: load, child: Text(t(context, 'Try again', 'حاول مرة أخرى'))))
                : data == null
                    ? const Center(child: CupertinoActivityIndicator())
                    : ListView(children: rows())),
      );
}

class Devices extends StatefulWidget {
  const Devices({super.key});
  @override
  State<Devices> createState() => _DevicesState();
}

class _DevicesState extends _LoadState<Devices> {
  @override
  String get path => 'me/sessions';

  @override
  Widget build(BuildContext context) => page(t(context, 'Your devices', 'أجهزتك'), () => [
        if ((data as List).isEmpty)
          Padding(padding: const EdgeInsets.all(16), child: Text(t(context,
              'Log out and in again to see this device here.', 'سجّل الخروج ثم الدخول ليظهر الجهاز هنا.'))),
        for (final s in data as List)
          CupertinoListTile(
              title: Text('${s['device']}'.isEmpty ? t(context, 'Unknown device', 'جهاز غير معروف') : '${s['device']}'),
              subtitle: Text('${t(context, 'Last used', 'آخر استخدام')} ${_day(s['lastAt'])}'),
              trailing: s['current'] == true
                  ? Text(t(context, 'This device', 'هذا الجهاز'))
                  : CupertinoButton(
                      onPressed: () async {
                        if (!await sure(context, t(context, 'Sign this device out?', 'هل تريد تسجيل خروج هذا الجهاز؟'), t(context, 'End', 'إنهاء'))) return;
                        if (!context.mounted) return;
                        await sync(context, () async {
                          await api('me/sessions/${s['id']}/end', {});
                          await load();
                        });
                      },
                      child: Text(t(context, 'End', 'إنهاء')))),
      ]);
}

class Creator extends StatefulWidget {
  const Creator({super.key});
  @override
  State<Creator> createState() => _CreatorState();
}

class _CreatorState extends _LoadState<Creator> {
  @override
  String get path => 'me/creator';

  @override
  Widget build(BuildContext context) => page(t(context, 'Creator stats', 'إحصائيات المبدع'), () => [
        for (final (key, label) in [
          ('posts', t(context, 'Posts', 'المنشورات')),
          ('glow', 'Glow'),
          ('comments', t(context, 'Comments from others', 'تعليقات الآخرين')),
          ('saves', t(context, 'Saves', 'مرات الحفظ')),
          ('awards', t(context, 'Awards', 'الجوائز')),
          ('followers', t(context, 'Followers', 'المتابعون')),
        ])
          CupertinoListTile(title: Text(label), additionalInfo: Text('${data[key]}')),
        Padding(padding: const EdgeInsets.all(16), child: Text(t(context, 'Most voted posts', 'أكثر منشوراتك تصويتاً'))),
        if ((data['top'] as List).isEmpty)
          Padding(padding: const EdgeInsets.all(16), child: Text(t(context, 'No posts yet.', 'لا توجد منشورات بعد.'))),
        for (final p in data['top'] as List)
          CupertinoListTile(
              title: Text('${p['text']}', maxLines: 2),
              subtitle: Text('p/${p['pond']} · 🗳 ${p['votes']} · 💬 ${p['comments']}')),
      ]);
}

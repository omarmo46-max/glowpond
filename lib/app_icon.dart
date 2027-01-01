import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'theme.dart';

const _channel = MethodChannel('glowpond/icon');

/// Only phones can change their launcher icon.
bool get canChangeIcon =>
    !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

class AppIconPage extends StatefulWidget {
  const AppIconPage({super.key});
  @override
  State<AppIconPage> createState() => _AppIconState();
}

class _AppIconState extends State<AppIconPage> {
  String chosen = 'default';
  var busy = false, failed = false;

  @override
  void initState() {
    super.initState();
    _channel.invokeMethod<String>('get').then((v) {
      if (mounted && v != null) setState(() => chosen = v);
    }).catchError((_) {
      if (mounted) setState(() => failed = true);
    });
  }

  Future<void> pick(String name) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await _channel.invokeMethod<void>('set', name);
      if (mounted) setState(() => chosen = name);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final icons = [
      ('default', t(context, 'Explorer', 'المستكشف'), 'assets/art/icon.webp'),
      for (final (id, en, ar) in [
        ('night', 'Night glow', 'توهج الليل'),
        ('sunrise', 'Sunrise', 'الشروق'),
        ('ocean', 'Ocean', 'المحيط'),
        ('sleepy', 'Sleepy', 'نعسان'),
        ('party', 'Party', 'حفلة'),
        ('gold', 'Gold', 'ذهبي'),
      ])
        (id, t(context, en, ar), 'assets/art/app_icons/$id.webp'),
    ];
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'App icon', 'أيقونة التطبيق'))),
      child: SafeArea(child: Column(children: [
        if (failed)
          Padding(padding: const EdgeInsets.all(12), child: Text(
              t(context, 'The icon could not be changed on this device.', 'مقدرناش نغير الأيقونة على الجهاز ده.'),
              textAlign: TextAlign.center)),
        Expanded(child: GridView.extent(
            maxCrossAxisExtent: 140,
            childAspectRatio: .78,
            padding: const EdgeInsets.all(16),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            children: [
              for (final (id, label, art) in icons)
                CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: busy || id == chosen ? null : () => pick(id),
                    child: Semantics(
                        selected: id == chosen,
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(width: 3, color: id == chosen ? teal : CupertinoColors.transparent)),
                              child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: Image.asset(art, width: 88, height: 88, fit: BoxFit.cover))),
                          const SizedBox(height: 6),
                          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                        ]))),
            ])),
      ])),
    );
  }
}

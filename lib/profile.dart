import 'gifts.dart';
import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'blocked.dart';
import 'chat.dart';
import 'community.dart';
import 'devices.dart';
import 'feed.dart';
import 'loading.dart';
import 'me.dart';
import 'models.dart';
import 'ponds.dart';
import 'progress.dart';
import 'theme.dart';

/// Animated backgrounds: fireflies, ripples, bubbles, aurora.
class Banner3 extends CustomPainter {
  Banner3(this.kind, this.v);
  final int kind;
  final double v;
  @override
  void paint(Canvas c, Size s) {
    c.clipRect(Offset.zero & s);
    c.drawRect(Offset.zero & s, Paint()..color = navy);
    for (var i = 0; i < 14; i++) {
      final x = (i * 73.0) % s.width, phase = (v + i / 14) % 1;
      final color = [yellow, teal, violet, pink][kind].withValues(alpha: 1 - phase);
      final p = Paint()..color = color;
      if (kind == 0) c.drawCircle(Offset(x + 10 * sin(phase * 2 * pi), (i * 37.0) % s.height), 3, p);
      if (kind == 1 && i < 5) {
        c.drawCircle(Offset(x, s.height / 2), 60 * phase, p..style = PaintingStyle.stroke..strokeWidth = 2);
      }
      if (kind == 2) c.drawCircle(Offset(x, s.height * (1 - phase)), 4.0 + i % 5, p);
      if (kind == 3) {
        c.drawRect(Rect.fromLTWH(i * s.width / 14, 0, s.width / 14 + 1, s.height * (.5 + .4 * sin((v + i / 14) * 2 * pi))),
            Paint()..color = (i.isEven ? teal : violet).withValues(alpha: .4));
      }
    }
  }

  @override
  bool shouldRepaint(Banner3 old) => old.v != v || old.kind != kind;
}

class UserPage extends ConsumerStatefulWidget {
  const UserPage(this.name, {super.key});
  final String name;
  @override
  ConsumerState<UserPage> createState() => _UserPageState();
}

class _UserPageState extends ConsumerState<UserPage> {
  Map info = {};
  int giftVisit = 0;

  Future<void> openGifts(String name, bool own, {bool send = false}) async {
    await Navigator.push(context, CupertinoPageRoute<void>(builder: (_) => GiftsPage(name, own: own, send: send)));
    if (mounted) setState(() => giftVisit++);
  }

  Future<void> load() => sync(context, () async {
        final data = await api('users/${widget.name}');
        if (!mounted) return;
        setState(() => info = data);
        await loadAuthor(ref.read(storeProvider), widget.name);
      });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> edit() async {
    final bio = await ask(context, t(context, 'About you (160)', 'نبذة عنك (160)'), info['bio'] ?? '');
    if (bio == null || !mounted) return;
    final banner = await showCupertinoModalPopup<int>(
        context: context,
        builder: (c) => CupertinoActionSheet(actions: [
              for (final (i, name) in ['Fireflies', 'Ripples', 'Bubbles', 'Aurora'].indexed)
                CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, i), child: Text(name)),
            ]));
    if (banner == null || !mounted) return;
    await sync(context, () async {
      await api('me/profile', {'bio': bio, 'banner': banner});
      await load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final name = widget.name;
    final own = s.user == name;
    final posts = s.visible.where((p) => p.author == name).toList()..sort((a, b) => a.age - b.age);
    final glow = (info['glow'] ?? posts.fold<int>(0, (n, p) => n + p.total)) as int;
    final level = levels.lastWhere((l) => glow >= l.$1, orElse: () => levels.first);
    final avatar = own ? s.avatar : List<int>.from(info['avatar'] ?? (posts.isEmpty ? [] : posts.first.avatar));
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(name)),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: SizedBox(height: 130, child: Loop(builder: (v) => CustomPaint(
                painter: Banner3(info['banner'] ?? 0, v),
                child: Center(child: Avatar(avatar, size: 96, photo: own ? s.photo : info['photo'], name: name)))))),
        const SizedBox(height: 8),
        Text('${level.$2} · Glow $glow', textAlign: TextAlign.center, style: TextStyle(color: level.$3)),
        if (online && info.isNotEmpty && info['limited'] != true) GiftShelf(name, key: ValueKey('$name-$giftVisit'), onOpen: () => openGifts(name, own)),
        if (online && info.isNotEmpty)
          CupertinoButton(
              onPressed: () => openGifts(name, own, send: !own),
              child: Text(own ? t(context, '🎁 My gifts', '🎁 هداياي') : t(context, '🎁 Send a gift', '🎁 ابعت هدية'))),
        if (info['limited'] == true)
          Padding(padding: const EdgeInsets.all(8), child: Text(
              t(context, 'This person limits who sees their details.', 'صاحب الحساب محدد مين يشوف تفاصيله.'), textAlign: TextAlign.center)),
        if (online && own && info.isNotEmpty)
          CupertinoListTile(
              title: Text(t(context, 'Who sees my profile details', 'مين يشوف تفاصيل صفحتي')),
              additionalInfo: Text({
                'all': t(context, 'Everyone', 'الكل'),
                'following': t(context, 'People I follow', 'اللي بتابعهم'),
                'none': t(context, 'Only me', 'أنا بس'),
              }[info['profileView']] ?? ''),
              onTap: () async {
                final view = await showCupertinoModalPopup<String>(
                    context: context,
                    builder: (c) => CupertinoActionSheet(actions: [
                          for (final (value, label) in [
                            ('all', t(c, 'Everyone', 'الكل')),
                            ('following', t(c, 'People I follow', 'اللي بتابعهم')),
                            ('none', t(c, 'Only me', 'أنا بس')),
                          ])
                            CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, value), child: Text(label)),
                        ]));
                if (view == null || !context.mounted) return;
                await sync(context, () async {
                  await api('me/profile-view', {'view': view});
                  await load();
                });
              }),
        if ((info['bio'] ?? '') != '') Text(info['bio'], textAlign: TextAlign.center),
        if (info.isNotEmpty && info['limited'] != true)
          Text('${info['followers'] == null ? '' : '${info['followers']} ${t(context, 'followers', 'متابع')} · ${info['following']} ${t(context, 'following', 'يتابع')} · '}${info['awards']} 🏅\n'
              '${t(context, 'Joined', 'انضم')} ${info['joined'].toString().substring(0, 10)}', textAlign: TextAlign.center),
        if ((info['status'] ?? '') != '') Text('💬 ${info['status']}', textAlign: TextAlign.center),
        if ((info['badges'] as List? ?? const []).isNotEmpty)
          Text(
              [
                for (final b in info['badges'] as List)
                  {
                    'year': t(context, '🎂 1 year', '🎂 سنة معنا'),
                    'glow': t(context, '✨ 100 Glow', '✨ 100 Glow'),
                    'awarded': t(context, '🏅 Awarded', '🏅 صاحب جوائز'),
                    'popular': t(context, '🤝 Popular', '🤝 محبوب'),
                  }[b] ?? '$b'
              ].join('  '),
              textAlign: TextAlign.center),
        if (online && own && info.isNotEmpty)
          CupertinoButton(
              onPressed: () async {
                var status = '${info['status'] ?? ''}';
                final save = await showCupertinoDialog<bool>(
                    context: context,
                    builder: (d) => CupertinoAlertDialog(
                          title: Text(t(d, 'Your status', 'حالتك')),
                          content: CupertinoTextFormFieldRow(initialValue: status, maxLength: 60, onChanged: (v) => status = v),
                          actions: [
                            CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(t(d, 'Cancel', 'إلغاء'))),
                            CupertinoDialogAction(onPressed: () => Navigator.pop(d, true), child: Text(t(d, 'Save', 'حفظ'))),
                          ],
                        ));
                if (save != true || !context.mounted) return;
                await sync(context, () async {
                  await api('me/status', {'status': status});
                  await load();
                });
              },
              child: Text(t(context, 'Set status', 'اكتب حالتك'))),
        if (online && own && info.isNotEmpty)
          CupertinoListTile(
              title: Text(t(context, 'Hide my follower counts', 'إخفاء أعداد المتابعين')),
              trailing: CupertinoSwitch(
                  value: info['hideFollows'] == true,
                  onChanged: (v) => sync(context, () async {
                        await api('me/hide-follows', {'hidden': v});
                        await load();
                      }))),
        if (online && s.user != null)
          Wrap(alignment: WrapAlignment.center, children: own
              ? [
                  CupertinoButton(onPressed: edit, child: Text(t(context, 'Edit profile', 'تعديل الصفحة'))),
                  CupertinoButton(
                      onPressed: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => const Creator())),
                      child: Text(t(context, 'Creator stats', 'إحصائيات المبدع'))),
                  CupertinoButton(
                      onPressed: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => const Devices())),
                      child: Text(t(context, 'Your devices', 'أجهزتك'))),
                ]
              : [
                  CupertinoButton(
                      child: Text(s.following.contains(name) ? t(context, 'Unfollow', 'إلغاء المتابعة') : t(context, 'Follow', 'متابعة')),
                      onPressed: () => sync(context, () async {
                            final r = await api('users/$name/follow', {});
                            s.change(() => r['following'] ? s.following.add(name) : s.following.remove(name));
                            await load();
                          })),
                  if (s.following.contains(name)) PostBell(name),
                  CupertinoButton(
                      child: Text(t(context, 'Message', 'مراسلة')),
                      onPressed: () => sync(context, () async {
                            final r = await api('dms/$name', {});
                            if (!context.mounted) return;
                            await Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => Room('dm:${r['id']}', name, null)));
                          })),
                  CupertinoButton(
                      child: Text(t(context, 'Block', 'حظر')),
                      onPressed: () async {
                        await setBlocked(context, s, name, true);
                        if (context.mounted) Navigator.pop(context);
                      }),
                ]),
        for (final p in posts) PostCard(p, key: ObjectKey(p)),
      ])),
    );
  }
}

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'blocked.dart';
import 'device.dart';
import 'bloop.dart';
import 'edit.dart';
import 'feed.dart';
import 'gift_on.dart';
import 'package:url_launcher/url_launcher.dart';
import 'models.dart';
import 'motion.dart';
import 'ponds.dart';
import 'sheet.dart';
import 'theme.dart';

Future<void> postMenu(BuildContext context, Store s, Post p, {bool full = false, WidgetRef? ref}) async {
  final own = s.user != null && s.user == p.author;
  final actions = {
    if (!own) 'spam': t(context, 'Report spam', 'بلاغ: سبام'),
    if (!own) 'abuse': t(context, 'Report abuse', 'بلاغ: إساءة'),
    if (online && p.id != null && s.user != null) 'save': p.saved ? t(context, 'Unsave', 'إلغاء الحفظ') : t(context, 'Save', 'حفظ'),
    if (online && ref != null && !own && p.id != null && s.user != null) 'gift': t(context, 'Send a gift', 'إرسال هدية'),
    if (p.image != null) 'download': t(context, 'Download picture', 'تنزيل الصورة'),
    'copy': t(context, 'Copy text', 'نسخ النص'),
    'share': t(context, 'Copy share card', 'نسخ بطاقة المشاركة'),
    if (p.id != null) 'link': t(context, 'Copy link', 'نسخ الرابط'),
    if (p.id != null) 'qr': t(context, 'QR code', 'رمز QR'),
    'why': t(context, 'Why am I seeing this?', 'لماذا يظهر لي هذا؟'),
    if (!own) 'less': t(context, 'Not interested in p/${p.pond}', 'غير مهتم بـ p/${p.pond}'),
    if (own) 'lock': p.locked ? t(context, 'Unlock comments', 'فتح التعليقات') : t(context, 'Lock comments', 'قفل التعليقات'),
    if (s.user != null) 'cross': t(context, 'Crosspost', 'إعادة نشر في بركة أخرى'),
    if (own && p.removed == null) 'edit': t(context, 'Edit post', 'تعديل المنشور'),
    if (online && s.user != null && p.id != null)
      'follow': s.followedPosts.contains(p.id) ? t(context, 'Unfollow post', 'إلغاء متابعة المنشور') : t(context, 'Follow post', 'متابعة المنشور'),
    if (online && own && p.id != null && p.removed == null) 'archive': t(context, 'Archive post', 'أرشفة المنشور'),
    if (online && own && p.id != null && p.removed == null && !p.shared) 'coauthor': t(context, 'Co-author', 'مشارك في الكتابة'),
    'hide': t(context, 'Hide post', 'إخفاء المنشور'),
    if (!own) 'block': '${t(context, 'Block', 'حظر')} ${p.author}',
    if (own && p.removed == null) 'delete': t(context, 'Delete post', 'حذف المنشور'),
  };
  const icons = {
    'save': CupertinoIcons.bookmark, 'gift': CupertinoIcons.gift, 'download': CupertinoIcons.arrow_down_to_line,
    'spam': CupertinoIcons.flag, 'abuse': CupertinoIcons.flag, 'copy': CupertinoIcons.doc_on_doc,
    'share': CupertinoIcons.photo_on_rectangle, 'link': CupertinoIcons.link, 'qr': CupertinoIcons.qrcode,
    'why': CupertinoIcons.question_circle, 'less': CupertinoIcons.hand_thumbsdown, 'lock': CupertinoIcons.lock,
    'cross': CupertinoIcons.repeat, 'edit': CupertinoIcons.pencil, 'follow': CupertinoIcons.bell,
    'archive': CupertinoIcons.archivebox, 'coauthor': CupertinoIcons.person_2, 'hide': CupertinoIcons.eye_slash,
    'block': CupertinoIcons.person_badge_minus, 'delete': CupertinoIcons.trash,
  };
  // Reports sit with block and hide at the bottom, like other large apps.
  const last = ['spam', 'abuse', 'block', 'hide', 'delete'];
  final keys = actions.keys.toList()..sort((a, b) => last.indexOf(a).compareTo(last.indexOf(b)));
  final pick = await pickSheet(context, t(context, 'More actions', 'مزيد من الإجراءات'),
      [for (final k in keys) (k, icons[k]!, actions[k]!)],
      danger: {'spam', 'abuse', 'block', 'delete'});
  if (pick == null) return;
  if (pick == 'save') {
    if (!context.mounted) return;
    final next = !p.saved;
    await sync(context, () async {
      await api('posts/${p.id}/save', {'saved': next});
      s.change(() => p.saved = next);
    });
    return;
  }
  if (pick == 'gift') {
    if (!context.mounted) return;
    await giveGift(context, ref!, kind: 'post', id: p.id!, postId: p.id!);
    return;
  }
  if (pick == 'download') {
    await launchUrl(Uri.parse('$apiUrl/media/${p.image}'), mode: LaunchMode.externalApplication);
    return;
  }
  if (pick == 'link' || pick == 'qr') {
    if (!context.mounted) return;
    await (pick == 'link' ? copyPostLink(context, p.id!) : showPostQr(context, p.id!));
    return;
  }
  if (pick == 'share') {
    await Clipboard.setData(ClipboardData(text: '🐸 Glowpond · p/${p.pond}\n${p.author}:\n\n${p.text}'));
    if (context.mounted) toast(context, t(context, 'Copied. Paste it anywhere.', 'تم النسخ. يمكنك لصقها في أي مكان.'));
    return;
  }
  if (pick == 'copy') {
    await Clipboard.setData(ClipboardData(text: p.text));
    return;
  }
  if (pick == 'follow') {
    if (!context.mounted) return;
    final on = !s.followedPosts.contains(p.id);
    await sync(context, () async {
      await api('posts/${p.id}/follow', {'following': on});
      s.change(() => on ? s.followedPosts.add(p.id!) : s.followedPosts.remove(p.id));
      if (context.mounted) {
        toast(context, on ? t(context, 'You will hear about new comments.', 'ستصلك إشعارات بالتعليقات الجديدة.') : t(context, 'Unfollowed', 'أُلغيت المتابعة'));
      }
    });
    return;
  }
  if (pick == 'archive') {
    if (!context.mounted) return;
    // Leaving first: the open page would otherwise keep showing the post.
    final nav = Navigator.of(context);
    await sync(context, () async {
      await api('posts/${p.id}/archive', {'archived': true});
      if (context.mounted) toast(context, t(context, 'Archived. Find it in Explore.', 'تمت الأرشفة. ستجده في «استكشاف».'));
      s.change(() => s.posts.remove(p));
      if (full && nav.canPop()) nav.pop();
    });
    return;
  }
  if (pick == 'coauthor') {
    if (!context.mounted) return;
    final name = await ask(context, t(context, 'Username to invite, empty to remove', 'اسم المستخدم المدعو، فارغ للإزالة'), p.coauthor ?? '');
    if (name == null || !context.mounted) return;
    await sync(context, () async {
      await api('posts/${p.id}/coauthor', {'username': name.trim()});
      // A new invite or a removal both clear the shown name until accepted.
      s.change(() => p.coauthor = null);
      if (context.mounted && name.trim().isNotEmpty) toast(context, t(context, 'Invite sent', 'تم إرسال الدعوة'));
    });
    return;
  }
  if (pick == 'why') {
    if (!context.mounted) return;
    final reason = own
        ? t(context, 'It is your own post.', 'هذا منشورك.')
        : s.following.contains(p.author)
            ? t(context, 'You follow ${p.author}.', 'أنت تتابع ${p.author}.')
            : s.joined.contains(p.pond)
                ? t(context, 'You joined p/${p.pond}.', 'أنت منضم إلى p/${p.pond}.')
                : t(context, 'It is a public post in p/${p.pond}.', 'منشور عام في p/${p.pond}.');
    await showCupertinoDialog<void>(
        context: context,
        builder: (c) => CupertinoAlertDialog(
              title: Text(t(c, 'Why this post', 'سبب ظهور المنشور')),
              content: Text(reason),
              actions: [CupertinoDialogAction(onPressed: () => Navigator.pop(c), child: Text(t(c, 'OK', 'حسناً')))],
            ));
    return;
  }
  if (pick == 'less') {
    s.change(() => s.mutedPonds.add(p.pond));
    if (context.mounted) {
      toast(context, t(context, 'p/${p.pond} is muted on Home. Undo in Blocked and muted.', 'كُتمت p/${p.pond} من الرئيسية. يمكنك التراجع من المحظورين والمكتومين.'));
    }
    return;
  }
  if (pick == 'lock') {
    final locked = !p.locked;
    if (online && p.id != null) {
      await sync(context, () async {
        await api('posts/${p.id}/lock', {'locked': locked});
        s.change(() => p.locked = locked);
      });
    } else {
      s.change(() => p.locked = locked);
    }
    return;
  }
  if (pick == 'cross' || pick == 'edit') {
    if (!context.mounted) return;
    final page = pick == 'cross'
        ? Composer(initialText: '${p.text}\n\n↪ p/${p.pond} · ${p.author}', initialSpans: p.fx)
        : EditText(p.text, p.fx, save: (text, spans) async {
            var ok = !online;
            await sync(context, () async {
              final r = await api('posts/${p.id}/edit', {'text': text, 'effects': spansJson(spans)}) as Map;
              ok = true;
              if (r['held'] == true && context.mounted) {
                toast(context, t(context, 'Your edit is waiting for a moderator’s approval', 'تعديلك في انتظار موافقة المشرف'));
              }
            });
            if (ok) {
              s.change(() {
                p.text = text;
                p.fx = spans;
                p.edited = true;
              });
            }
            return ok;
          });
    await Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(builder: (_) => page));
    return;
  }
  if (pick == 'delete') {
    if (!context.mounted) return;
    final sure = await showCupertinoDialog<bool>(
        context: context,
        builder: (c) => CupertinoAlertDialog(
              title: Text(t(c, 'Delete this post?', 'حذف هذا المنشور؟')),
              content: Text(t(c, 'Its comments go with it.', 'ستُحذف تعليقاته معه.')),
              actions: [
                CupertinoDialogAction(onPressed: () => Navigator.pop(c, false), child: Text(t(c, 'Cancel', 'إلغاء'))),
                CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(c, true), child: Text(t(c, 'Delete', 'حذف'))),
              ],
            ));
    if (sure != true || !context.mounted) return;
    var ok = !online;
    await sync(context, () async {
      await api('posts/${p.id}/delete', {});
      ok = true;
    });
    if (!ok) return;
    s.change(() => s.posts.remove(p));
    if (full && context.mounted) Navigator.pop(context);
    return;
  }
  if (pick == 'block') {
    if (context.mounted &&
        await sure(context, t(context, 'Block ${p.author}?', 'حظر ${p.author}؟'), t(context, 'Block', 'حظر')) &&
        context.mounted) {
      await setBlocked(context, s, p.author, true);
    }
    return;
  }
  if ((pick == 'spam' || pick == 'abuse') && context.mounted) {
    var sent = !online;
    await sync(context, () async {
      await api('posts/${p.id}/report', {'reason': pick});
      sent = true;
    });
    // A report that did not arrive is not recorded as received.
    if (!sent) return;
    if (context.mounted) toast(context, t(context, 'Report sent', 'تم إرسال البلاغ'));
  }
  if (pick == 'hide' && online && s.user != null && p.id != null && context.mounted) {
    var ok = false;
    await sync(context, () async {
      await api('posts/${p.id}/hide', {'hidden': true});
      ok = true;
    });
    if (!ok) return;
  }
  s.change(() {
    if (pick == 'hide') {
      s.hidden.add(p);
      if (p.id != null) s.hiddenIds.add(p.id!);
    } else {
      s.reports[p] = pick;
      s.notes.insert(0, 'Report received: p/${p.pond}');
    }
  });
}

class Alerts extends ConsumerWidget {
  const Alerts({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(storeProvider).notes;
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Notifications', 'الإشعارات'))),
      child: SafeArea(child: notes.isEmpty
          ? const Center(child: Bloop(mood: Mood.sleepy))
          : ListView(children: [for (final n in notes) CupertinoListTile(title: Text(n))])),
    );
  }
}

class ModQueue extends ConsumerWidget {
  const ModQueue({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Mod queue (demo)', 'طابور البلاغات (تجريبي)'))),
      child: SafeArea(child: s.reports.isEmpty
          ? const Center(child: Bloop(mood: Mood.happy))
          : ListView(children: [
              for (final r in s.reports.entries.toList())
                CupertinoListSection.insetGrouped(children: [
                  CupertinoListTile(title: Text(r.key.text), subtitle: Text('${r.key.author}: ${r.value}')),
                  CupertinoListTile(
                      title: Text(t(context, 'Remove post', 'إزالة المنشور')),
                      onTap: () => s.change(() {
                            r.key.removed = r.value;
                            s.reports.remove(r.key);
                          })),
                  CupertinoListTile(
                      title: Text(t(context, 'Dismiss', 'تجاهل')),
                      onTap: () => s.change(() => s.reports.remove(r.key))),
                ]),
            ])),
    );
  }
}

class HiddenPosts extends ConsumerStatefulWidget {
  const HiddenPosts({super.key});
  @override
  ConsumerState<HiddenPosts> createState() => _HiddenState();
}

class _HiddenState extends ConsumerState<HiddenPosts> {
  List? remote;
  bool get server => online && ref.read(storeProvider).user != null;

  Future<void> load() => sync(context, () async {
        final r = await api('me/hidden') as List;
        if (mounted) setState(() => remote = r);
      });

  @override
  void initState() {
    super.initState();
    if (server) WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> show(String? id, Post? post) async {
    final s = ref.read(storeProvider);
    var ok = !server || id == null;
    if (!ok) {
      await sync(context, () async {
        await api('posts/$id/hide', {'hidden': false});
        ok = true;
      });
    }
    if (!ok) return;
    s.change(() {
      s.hiddenIds.remove(id);
      s.hidden.removeWhere((p) => p == post || (id != null && p.id == id));
    });
    if (server && mounted) await load();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final rows = server
        ? [for (final p in remote ?? []) (p['id'] as String?, null as Post?, p['text'] as String, 'p/${p['pond']} · ${p['author']}')]
        : [for (final p in s.hidden) (p.id, p as Post?, p.text, 'p/${p.pond} · ${p.author}')];
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Hidden posts', 'المنشورات المخفية'))),
      child: SafeArea(child: server && remote == null
          ? const Center(child: CupertinoActivityIndicator())
          : rows.isEmpty
              ? Center(child: Text(t(context, 'Nothing hidden.', 'لا توجد منشورات مخفية.')))
              : ListView(children: [
                  for (final r in rows)
                    CupertinoListTile(
                        title: Text(r.$3),
                        subtitle: Text(r.$4),
                        trailing: CupertinoButton(
                            onPressed: () => show(r.$1, r.$2), child: Text(t(context, 'Show', 'إظهار')))),
                ])),
    );
  }
}

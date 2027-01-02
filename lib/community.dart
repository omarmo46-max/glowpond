import 'package:flutter/cupertino.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api.dart';
import 'feed.dart';
import 'models.dart';
import 'motion.dart';
import 'theme.dart';

/// The quoted post inside a repost.
class SharedPost extends StatelessWidget {
  const SharedPost(this.original, {super.key});
  final Map? original; // null once the first post is gone
  @override
  Widget build(BuildContext context) {
    final o = original;
    return GestureDetector(
      onTap: o == null ? null : () => sync(context, () async {
            final p = parsePost(await api('posts/${o['id']}'), {}, [], [], {});
            if (!context.mounted) return;
            await Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => PostPage(p)));
          }),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(border: Border.all(color: teal), borderRadius: BorderRadius.circular(14)),
        child: o == null
            ? Text(t(context, 'This post is no longer available.', 'لم يعد هذا المنشور متاحاً.'))
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('🔁 ${o['author']} · p/${o['pond']}', style: const TextStyle(fontSize: 13, color: teal)),
                Text('${o['text']}', maxLines: 6, overflow: TextOverflow.ellipsis),
                if (o['image'] != null) PostImage(o['image']),
              ]),
      ),
    );
  }
}

Future<void> repost(BuildContext context, Store s, Post post) async {
  final ponds = s.joined.toList()..sort();
  if (ponds.isEmpty) return toast(context, t(context, 'Join a pond first', 'انضم إلى بركة أولاً'));
  final pond = await showCupertinoModalPopup<String>(
      context: context,
      builder: (c) => CupertinoActionSheet(
            title: Text(t(c, 'Share to which pond?', 'في أي بركة تريد مشاركته؟')),
            actions: [for (final p in ponds) CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, p), child: Text('p/$p'))],
            cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
          ));
  if (pond == null || !context.mounted) return;
  var text = '';
  final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
            title: Text(t(d, 'Add a comment (optional)', 'اكتب تعليقك (اختياري)')),
            content: CupertinoTextField(maxLines: 4, minLines: 1, maxLength: 1000, onChanged: (v) => text = v),
            actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(t(d, 'Cancel', 'إلغاء'))),
              CupertinoDialogAction(onPressed: () => Navigator.pop(d, true), child: Text(t(d, 'Share', 'مشاركة'))),
            ],
          ));
  if (ok != true || !context.mounted) return;
  await sync(context, () async {
    final r = await api('posts/${post.id}/repost', {'pond': pond, 'text': text}) as Map;
    await reload(s, keep: true);
    if (!context.mounted) return;
    toast(context, r['held'] == true ? t(context, 'Waiting for a moderator', 'في انتظار موافقة المشرف') : t(context, 'Shared', 'تمت المشاركة'));
  });
}

/// The moderators' approval switch and waiting posts.
class ApprovalQueue extends StatefulWidget {
  const ApprovalQueue(this.pond, {super.key});
  final String pond;
  @override
  State<ApprovalQueue> createState() => _QueueState();
}

class _QueueState extends State<ApprovalQueue> {
  Map? data;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  Future<void> load() => sync(context, () async {
        final r = await api('ponds/${widget.pond}/pending') as Map;
        if (mounted) setState(() => data = r);
      });

  Future<void> act(String path, Map body) => sync(context, () async {
        await api(path, body);
        await load();
      });

  Future<void> reject(String id) async {
    var reason = '';
    final ok = await showCupertinoDialog<bool>(
        context: context,
        builder: (d) => CupertinoAlertDialog(
              title: Text(t(d, 'Why reject it?', 'سبب الرفض؟')),
              content: CupertinoTextField(maxLength: 200, onChanged: (v) => reason = v.trim()),
              actions: [
                CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(t(d, 'Cancel', 'إلغاء'))),
                CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(d, true), child: Text(t(d, 'Reject', 'رفض'))),
              ],
            ));
    if (ok == true && reason.isNotEmpty && mounted) await act('posts/$id/decide', {'approve': false, 'reason': reason});
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    final posts = (d?['posts'] as List?) ?? const [];
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Approval queue', 'طابور الموافقة'))),
      child: SafeArea(
          child: d == null
              ? const Center(child: CupertinoActivityIndicator())
              : ListView(children: [
                  CupertinoListTile(
                      title: Text(t(context, 'Approve posts first', 'موافقة قبل النشر')),
                      trailing: CupertinoSwitch(value: d['approval'] == true, onChanged: (v) => act('ponds/${widget.pond}/approval', {'on': v}))),
                  if (posts.isEmpty)
                    Padding(padding: const EdgeInsets.all(32), child: Text(t(context, 'Nothing is waiting.', 'لا يوجد شيء في الانتظار.'), textAlign: TextAlign.center)),
                  for (final p in posts)
                    Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${p['author']}', style: const TextStyle(color: teal)),
                          Text('${p['text']}'),
                          if (p['shared'] != null) Text('🔁 ${p['shared']}'),
                          if (p['link'] != null) Text('${p['link']}'),
                          for (final option in p['poll'] as List) Text('• $option'),
                          for (final image in p['images'] as List) PostImage(image),
                          if (p['video'] == true) Text(t(context, 'Has a video', 'يحتوي على فيديو')),
                          Row(children: [
                            CupertinoButton(onPressed: () => act('posts/${p['id']}/decide', {'approve': true}), child: Text(t(context, 'Approve', 'موافقة'))),
                            CupertinoButton(onPressed: () => reject(p['id']), child: Text(t(context, 'Reject', 'رفض'))),
                          ]),
                        ])),
                ])),
    );
  }
}

/// Username, who may message you, and other sessions.
class AccountSafety extends StatefulWidget {
  const AccountSafety(this.store, {super.key});
  final Store store;
  @override
  State<AccountSafety> createState() => _SafetyState();
}

class _SafetyState extends State<AccountSafety> {
  String? policy;
  final name = TextEditingController();

  @override
  void initState() {
    super.initState();
    name.text = widget.store.user ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) => sync(context, () async {
          final r = await api('me/social') as Map;
          if (mounted) setState(() => policy = r['dmPolicy']);
        }));
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Account and safety', 'الحساب والأمان'))),
        child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
          Text(t(context, 'Username (once every 30 days)', 'اسم المستخدم (مرة كل 30 يوم)')),
          CupertinoTextField(controller: name, maxLength: 20, autocorrect: false),
          CupertinoButton(
              onPressed: () => sync(context, () async {
                    final before = widget.store.user;
                    await api('account/username', {'username': name.text.trim()});
                    final me = await api('me') as Map;
                    if (before != null) await renameLocal(before, '${me['username']}');
                    await reload(widget.store);
                    if (context.mounted) toast(context, t(context, 'Saved', 'تم الحفظ'));
                  }),
              child: Text(t(context, 'Change name', 'تغيير الاسم'))),
          Text(t(context, 'Who can start a chat with you', 'من يمكنه بدء محادثة معك')),
          const SizedBox(height: 8),
          if (policy == null)
            const CupertinoActivityIndicator()
          else
            CupertinoSlidingSegmentedControl<String>(
                groupValue: policy,
                onValueChanged: (v) => sync(context, () async {
                      await api('me/dm-policy', {'policy': v});
                      if (mounted) setState(() => policy = v);
                    }),
                children: {
                  'all': Text(t(context, 'Everyone', 'الكل')),
                  'following': Text(t(context, 'People I follow', 'من أتابعهم')),
                  'none': Text(t(context, 'No one', 'لا أحد')),
                }),
          const SizedBox(height: 24),
          CupertinoButton(
              onPressed: () => sync(context, () async {
                    final r = await api('account/signout-others', {}) as Map;
                    await const FlutterSecureStorage().write(key: 'token', value: r['token']);
                    // The saved-accounts list must hold the new token too.
                    await refreshSession(widget.store);
                    if (context.mounted) toast(context, t(context, 'Other devices signed out', 'تم تسجيل الخروج من الأجهزة الأخرى'));
                  }),
              child: Text(t(context, 'Sign out other devices', 'تسجيل الخروج من الأجهزة الأخرى'))),
        ])),
      );
}

/// Turns notices for a followed person's posts on or off.
class PostBell extends StatefulWidget {
  const PostBell(this.name, {super.key});
  final String name;
  @override
  State<PostBell> createState() => _BellState();
}

class _BellState extends State<PostBell> {
  bool? on;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => sync(context, () async {
          final r = await api('me/social') as Map;
          if (mounted) setState(() => on = (r['bells'] as List).contains(widget.name));
        }));
  }

  @override
  Widget build(BuildContext context) => CupertinoButton(
      onPressed: on == null
          ? null
          : () => sync(context, () async {
                await api('users/${widget.name}/bell', {'on': !on!});
                if (mounted) setState(() => on = !on!);
              }),
      child: Icon(on == true ? CupertinoIcons.bell_fill : CupertinoIcons.bell,
          semanticLabel: t(context, 'Notify me about their posts', 'أشعرني بمنشوراته')));
}

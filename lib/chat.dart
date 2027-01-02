import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api.dart';
import 'device.dart';
import 'chat_files.dart';
import 'blocked.dart';
import 'bloop.dart';
import 'loading.dart';
import 'links.dart';
import 'models.dart';
import 'motion.dart';
import 'saved.dart';
import 'stickers.dart';
import 'groups.dart';
import 'theme.dart';

/// A message that is exactly one uploaded picture.
final _picture = RegExp(r'^\[img:([A-Za-z0-9_.-]+)\]$');

/// Where a conversation sorts: pinned, then ordinary, then muted.
int chatRank(Set<String> flags, Object? id) => flags.contains('pinnedDm:$id') ? 0 : flags.contains('mutedDm:$id') ? 2 : 1;

class Chats extends ConsumerStatefulWidget {
  const Chats({super.key});
  @override
  ConsumerState<Chats> createState() => _ChatsState();
}

class _ChatsState extends ConsumerState<Chats> {
  List dms = [];
  final name = TextEditingController();

  Future<void> load() => sync(context, () async {
        final r = await api('dms') as List;
        if (mounted) setState(() => dms = r);
      });

  @override
  void initState() {
    super.initState();
    // Without this the conversations and requests stay hidden until a manual refresh.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (online && mounted && ref.read(storeProvider).user != null) load();
    });
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void open(String room, String title, [Map? dm]) => Navigator.of(context, rootNavigator: true)
      .push(CupertinoPageRoute(builder: (_) => Room(room, title, dm)))
      .then((_) {
        if (mounted && ref.read(storeProvider).user != null) load();
      });

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(t(context, 'Chat', 'الدردشة')),
        trailing: online && s.user != null
            ? CupertinoButton(padding: EdgeInsets.zero, onPressed: load, child: Icon(CupertinoIcons.refresh, semanticLabel: t(context, 'Retry', 'إعادة المحاولة')))
            : null,
      ),
      child: SafeArea(child: s.user == null
          ? Center(child: Text(t(context, 'Sign up to chat.', 'سجّل لتدردش.')))
          : ListView(children: [
              if (online)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: CupertinoTextField(
                    controller: name,
                    padding: const EdgeInsets.all(12),
                    prefix: const Padding(padding: EdgeInsetsDirectional.only(start: 12), child: Icon(CupertinoIcons.person_add)),
                    placeholder: t(context, 'Message a username', 'راسل اسم مستخدم'),
                    onSubmitted: (v) => sync(context, () async {
                      if (v.trim().isEmpty) return;
                      final r = await api('dms/${Uri.encodeComponent(v.trim())}', {});
                      name.clear();
                      if (mounted) open('dm:${r['id']}', v.trim());
                    }),
                  ),
                ),
              CupertinoListSection.insetGrouped(children: [
                CupertinoListTile(
                    leading: const Icon(CupertinoIcons.bookmark_fill),
                    title: Text(t(context, 'Saved messages', 'الرسائل المحفوظة')),
                    trailing: const CupertinoListTileChevron(),
                    onTap: () => Navigator.of(context, rootNavigator: true)
                        .push(CupertinoPageRoute<void>(builder: (_) => SavedMessages(s.user!)))),
                if (online)
                  CupertinoListTile(
                      leading: const Icon(CupertinoIcons.eye_slash),
                      title: Text(t(context, 'Chat privacy', 'خصوصية الدردشة')),
                      trailing: const CupertinoListTileChevron(),
                      onTap: () => Navigator.of(context, rootNavigator: true)
                          .push(CupertinoPageRoute<void>(builder: (_) => const ChatPrivacy()))),
              ]),
              if (online && dms.isEmpty)
                Padding(
                    padding: const EdgeInsets.fromLTRB(32, 8, 32, 8),
                    child: Text(t(context, 'No conversations yet. Type a username above to start one.', 'لا توجد محادثات بعد. اكتب اسم مستخدم بالأعلى لتبدأ.'),
                        textAlign: TextAlign.center, style: const TextStyle(color: CupertinoColors.systemGrey))),
              if (dms.isNotEmpty)
                CupertinoListSection.insetGrouped(header: Text(t(context, 'Direct messages', 'الرسائل الخاصة')), children: [
                  // Pinned conversations come first and muted ones last.
                  for (final d in [...dms]..sort((a, b) => chatRank(s.flags, a['id']) - chatRank(s.flags, b['id'])))
                    CupertinoListTile(
                      leading: const Icon(CupertinoIcons.person_circle_fill),
                      title: Text(d['other'],
                          style: (d['unread'] ?? 0) > 0 ? const TextStyle(fontWeight: FontWeight.w900) : null),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        if ((d['unread'] ?? 0) > 0) CountBadge(d['unread']),
                        for (final (flag, on, off, label) in [
                          ('pinnedDm:${d['id']}', CupertinoIcons.pin_fill, CupertinoIcons.pin, t(context, 'Pin', 'تثبيت')),
                          ('mutedDm:${d['id']}', CupertinoIcons.bell_slash_fill, CupertinoIcons.bell, t(context, 'Mute', 'كتم')),
                        ])
                          CupertinoButton(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              onPressed: () => s.change(() => s.flags.contains(flag) ? s.flags.remove(flag) : s.flags.add(flag)),
                              child: Icon(s.flags.contains(flag) ? on : off, size: 20, semanticLabel: label)),
                      ]),
                      subtitle: d['accepted'] ? null : Text(t(context, 'Message request', 'طلب مراسلة')),
                      onTap: () => open('dm:${d['id']}', d['other'], d),
                    ),
                ]),
              if (online) Groups(open: (room, title) => open(room, title)),
              if (s.joined.any((p) => p != profilePond))
                CupertinoListSection.insetGrouped(header: Text(t(context, 'Community rooms', 'غرف البرك')), children: [
                  for (final p in s.joined.where((p) => p != profilePond))
                    CupertinoListTile(
                        leading: const Icon(CupertinoIcons.circle_grid_hex),
                        title: Text('p/$p'),
                        trailing: const CupertinoListTileChevron(),
                        onTap: () => open('pond:$p', 'p/$p')),
                ]),
            ])),
    );
  }
}

class ChatPrivacy extends StatefulWidget {
  const ChatPrivacy({super.key});
  @override
  State<ChatPrivacy> createState() => _PrivacyState();
}

class _PrivacyState extends State<ChatPrivacy> {
  Map? values;

  Future<void> load() => sync(context, () async {
        final r = await api('chat-privacy') as Map;
        if (mounted) setState(() => values = r);
      });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  @override
  Widget build(BuildContext context) {
    final v = values;
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Chat privacy', 'خصوصية الدردشة'))),
      child: SafeArea(child: v == null
          ? Center(child: CupertinoButton(onPressed: load, child: Text(t(context, 'Load', 'تحميل'))))
          : ListView(children: [
              for (final e in {
                'hideSeen': t(context, 'Hide my last seen', 'إخفاء آخر ظهوري'),
                'hideRead': t(context, 'Hide read receipts', 'إخفاء قراءة الرسائل'),
              }.entries)
                CupertinoListTile(
                    title: Text(e.value),
                    trailing: CupertinoSwitch(
                        value: v[e.key] == true,
                        onChanged: (on) => sync(context, () async {
                              final next = {...v, e.key: on};
                              await api('chat-privacy', next);
                              if (mounted) setState(() => values = next);
                            }))),
              Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(t(context, 'What you hide, you also stop seeing from others.', 'ما تخفيه لن يظهر لك لدى الآخرين.'))),
            ])),
    );
  }
}

class Room extends ConsumerStatefulWidget {
  const Room(this.room, this.title, this.dm, {super.key});
  final String room, title;
  final Map? dm;
  @override
  ConsumerState<Room> createState() => _RoomState();
}

class _RoomState extends ConsumerState<Room> {
  final input = TextEditingController();
  var messages = <(String, String, String?, String, String, String)>[]; // author, text, id, quote, time, reactions; newest first
  var editedIds = <String>{};
  var take = 100; // newest messages asked for; grows with "Older messages"
  var more = false;
  (String, String, String?, String, String, String)? replying;
  WebSocket? socket;
  String? typist;
  Timer? hide, retry;
  var tries = 0; // failed connections in a row, to wait longer each time
  var lastSignal = DateTime(0);
  var sending = false;
  String? pinned, find; // find is null while the search box is closed
  DateTime? seen, readUntil, lastMine;
  var vanishHours = 0;

  String vanishName(BuildContext c, int h) => switch (h) {
        0 => t(c, 'Off', 'إيقاف'),
        1 => t(c, '1 hour', 'ساعة'),
        24 => t(c, '1 day', 'يوم'),
        _ => t(c, '1 week', 'أسبوع'),
      };

  Future<void> pickVanish() async {
    final hours = await showCupertinoModalPopup<int>(
        context: context,
        builder: (c) => CupertinoActionSheet(
              title: Text(t(c, 'Disappearing messages', 'الرسائل المختفية')),
              message: Text(t(c, 'Applies to new messages, for both of you. Copies saved or forwarded stay.',
                  'تسري على الرسائل الجديدة للطرفين. النسخ المحفوظة أو المعاد توجيهها تبقى.')),
              actions: [
                for (final h in [0, 1, 24, 168])
                  CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, h), child: Text(vanishName(c, h))),
              ],
              cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
            ));
    if (hours == null || !mounted) return;
    await sync(context, () async {
      await api('dms/${widget.room.substring(3)}/vanish', {'hours': hours});
      await load();
    });
  }

  Future<void> loadPin() async {
    try {
      final v = await const FlutterSecureStorage().read(key: 'pinned_${ref.read(storeProvider).user}_${widget.room}');
      if (mounted) setState(() => pinned = v);
    } catch (e) {
      debugPrint('$e');
    }
  }

  Future<void> pin(String? text) async {
    setState(() => pinned = text);
    try {
      await const FlutterSecureStorage().write(key: 'pinned_${ref.read(storeProvider).user}_${widget.room}', value: text);
    } catch (e) {
      debugPrint('$e');
    }
  }

  Future<void> save(String line) async {
    final user = ref.read(storeProvider).user!;
    final ok = await addSaved(user, line);
    if (mounted) toast(context, ok ? t(context, 'Saved ✓', 'تم الحفظ ✓') : t(context, 'Could not save', 'تعذر الحفظ'));
  }

  /// Sends the text to another person; the server's message rules still apply.
  Future<void> forward(String text) async {
    var name = '';
    final ok = await showCupertinoDialog<bool>(
        context: context,
        builder: (c) => CupertinoAlertDialog(
              title: Text(t(c, 'Forward to', 'إعادة توجيه إلى')),
              content: CupertinoTextField(placeholder: t(c, 'Username', 'اسم المستخدم'), onChanged: (v) => name = v.trim()),
              actions: [
                CupertinoDialogAction(onPressed: () => Navigator.pop(c, false), child: Text(t(c, 'Cancel', 'إلغاء'))),
                CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(c, true), child: Text(t(c, 'Send', 'إرسال'))),
              ],
            ));
    if (ok != true || name.isEmpty || !mounted) return;
    await sync(context, () async {
      final r = await api('dms/${Uri.encodeComponent(name)}', {});
      await api('chat/dm:${r['id']}', {'text': text});
      if (mounted) toast(context, t(context, 'Sent ✓', 'تم الإرسال ✓'));
    });
  }

  /// At most one signal every two seconds.
  void typed(String v) {
    if (v.isEmpty || DateTime.now().difference(lastSignal).inSeconds < 2) return;
    lastSignal = DateTime.now();
    socket?.add('typing|${widget.room}');
  }

  void heard(dynamic data) {
    if (!mounted) return;
    final parts = '$data'.split('|');
    if (parts.length == 3 && parts[0] == 'typing' && parts[1] == widget.room) {
      if (ref.read(storeProvider).blocked.contains(parts[2])) return;
      setState(() => typist = parts[2]);
      hide?.cancel();
      hide = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => typist = null);
      });
    } else if (data == widget.room) {
      setState(() => typist = null);
      load();
    }
  }

  /// Tries again in a few seconds, then catches up on missed messages.
  void reconnect() {
    socket = null;
    retry?.cancel();
    if (mounted) {
      // 3, 6, 12, 24, 48, then every minute: a dead network is not hammered.
      final wait = Duration(seconds: tries < 5 ? 3 << tries : 60);
      tries++;
      retry = Timer(wait, () async {
        await connect();
        if (mounted && socket != null) load();
      });
    }
  }
  late Map? dm = widget.dm;
  late var request = dm != null && dm!['incoming'] && !dm!['accepted'];

  /// A chat opened by username carries no details, so a waiting request could not be answered.
  Future<void> findDm() async {
    if (dm != null || !online || !widget.room.startsWith('dm:')) return;
    await sync(context, () async {
      final rows = await api('dms') as List;
      final found = rows.where((d) => 'dm:${d['id']}' == widget.room);
      if (found.isEmpty || !mounted) return;
      setState(() {
        dm = found.first as Map;
        request = dm!['incoming'] && !dm!['accepted'];
      });
    });
  }

  Future<void> load() => sync(context, () async {
        final r = await api('chat/${widget.room}?take=$take') as List;
        if (mounted) setState(() => more = r.length == take && take < 1000);
        if (widget.room.startsWith('dm:')) {
          final st = await api('dms/${widget.room.substring(3)}/state') as Map;
          final me = ref.read(storeProvider).user;
          final mine = [for (final m in r) if (m['author'] == me) m['at'] as String];
          if (mounted) {
            setState(() {
              seen = DateTime.tryParse(st['seen'] ?? '')?.toLocal();
              readUntil = DateTime.tryParse(st['read'] ?? '')?.toLocal();
              lastMine = mine.isEmpty ? null : DateTime.tryParse(mine.first)?.toLocal();
              vanishHours = st['vanishHours'];
            });
          }
        }
        if (mounted) setState(() => editedIds = {for (final m in r) if (m['edited'] == true) m['id'] as String});
        if (mounted) setState(() => messages = [for (final m in r) (m['author'], m['text'], m['id'], m['quote'] ?? '', clock(m['at']), summary(m['reactions']))]);
      });

  /// "❤️ 2  🔥" from the list the server sends.
  String summary(dynamic list) {
    final count = <String, int>{};
    for (final e in (list as List? ?? const [])) {
      count['$e'] = (count['$e'] ?? 0) + 1;
    }
    return count.entries.map((e) => e.value > 1 ? '${e.key} ${e.value}' : e.key).join('  ');
  }

  void react((String, String, String?, String, String, String) m, String emoji) {
    if (m.$3 != null) {
      sync(context, () async {
        await api('messages/${m.$3}/react', {'emoji': emoji});
        await load();
      });
      return;
    }
    final i = messages.indexOf(m);
    if (i < 0) return;
    setState(() => messages[i] = (m.$1, m.$2, m.$3, m.$4, m.$5, m.$6 == emoji ? '' : emoji));
  }

  String clock(String? at) {
    final d = DateTime.tryParse(at ?? '')?.toLocal() ?? DateTime.now();
    final time = '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final now = DateTime.now();
    if (d.year == now.year && d.month == now.month && d.day == now.day) return time;
    // Older messages also say which day they are from.
    return '${d.day}/${d.month}${d.year == now.year ? '' : '/${d.year}'} $time';
  }

  Future<void> connect() async {
    if (!online) return;
    try {
      final token = await const FlutterSecureStorage().read(key: 'token');
      final ws = await WebSocket.connect('${apiUrl.replaceFirst('http', 'ws')}/live',
          headers: {'authorization': 'Bearer $token'});
      if (!mounted) {
        ws.close();
        return;
      }
      tries = 0;
      socket = ws..listen(heard, onError: (_) {}, onDone: reconnect);
    } catch (e) {
      debugPrint('$e');
      reconnect();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      load();
      findDm();
      loadPin();
      connect();
    });
  }

  @override
  void dispose() {
    hide?.cancel();
    retry?.cancel();
    socket?.close();
    input.dispose();
    super.dispose();
  }

  Future<void> send(String v) async {
    final text = v.trim();
    if (text.isEmpty || sending) return;
    final typedText = v == input.text;
    if (!online) {
      if (typedText) input.clear();
      final q = replying == null ? '' : '${replying!.$1}: ${replying!.$2}';
      setState(() {
        messages.insert(0, (ref.read(storeProvider).user!, text, null, q, clock(null), ''));
        replying = null;
      });
      return;
    }
    sending = true;
    await sync(context, () async {
      await api('chat/${widget.room}', {'text': text, if (replying?.$3 != null) 'replyTo': replying!.$3});
      if (mounted) setState(() => replying = null);
      // Cleared only once sent, so a failure never loses the message.
      if (mounted && typedText && input.text == v) input.clear();
      await load();
    });
    sending = false;
  }

  Future<void> editMessage((String, String, String?, String, String, String) m) async {
    final field = TextEditingController(text: m.$2);
    final text = await showCupertinoDialog<String>(
        context: context,
        builder: (d) => CupertinoAlertDialog(
              title: Text(t(d, 'Edit message', 'تعديل الرسالة')),
              content: CupertinoTextField(controller: field, maxLines: 4, minLines: 1, maxLength: 2000, autofocus: true),
              actions: [
                CupertinoDialogAction(onPressed: () => Navigator.pop(d), child: Text(t(d, 'Cancel', 'إلغاء'))),
                CupertinoDialogAction(onPressed: () => Navigator.pop(d, field.text.trim()), child: Text(t(d, 'Save', 'حفظ'))),
              ],
            ));
    if (text == null || text.isEmpty || text == m.$2 || !mounted) return;
    if (m.$3 == null) {
      final i = messages.indexOf(m);
      if (i >= 0) setState(() => messages[i] = (m.$1, text, null, m.$4, m.$5, m.$6));
      return;
    }
    await sync(context, () async {
      await api('messages/${m.$3}/edit', {'text': text});
      await load();
    });
  }

  Future<void> actions((String, String, String?, String, String, String) m, bool mine) {
    Haptics.mediumImpact();
    return showCupertinoModalPopup<void>(
      context: context,
      builder: (c) {
        Widget item(String label, VoidCallback run, {bool danger = false}) => CupertinoActionSheetAction(
            isDestructiveAction: danger,
            onPressed: () {
              Navigator.pop(c);
              run();
            },
            child: Text(label));
        return CupertinoActionSheet(
          message: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (final emoji in const ['❤️', '😂', '👍', '🔥', '😮', '😢'])
              CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    Navigator.pop(c);
                    react(m, emoji);
                  },
                  child: Text(emoji, style: const TextStyle(fontSize: 28))),
          ]),
          actions: [
            item(t(c, 'Reply', 'رد'), () => setState(() => replying = m)),
            item(t(c, 'Copy', 'نسخ'), () => Clipboard.setData(ClipboardData(text: m.$2))),
            item(t(c, 'Save', 'حفظ'), () => save('${m.$1}: ${m.$2}')),
            item(t(c, 'Pin', 'تثبيت'), () => pin('${m.$1}: ${m.$2}')),
            if (online) item(t(c, 'Forward', 'إعادة توجيه'), () => forward(m.$2)),
            if (mine && !(m.$2.startsWith(':') && m.$2.endsWith(':')) && parseFile(m.$2) == null && parsePlace(m.$2) == null && !_picture.hasMatch(m.$2))
              item(t(c, 'Edit', 'تعديل'), () => editMessage(m)),
            if (mine)
              item(t(c, 'Delete', 'حذف'), () async {
                // A message cannot be brought back, so ask first.
                if (!await sure(context, t(context, 'Delete this message?', 'حذف هذه الرسالة؟'), t(context, 'Delete', 'حذف')) || !mounted) return;
                if (m.$3 == null) {
                  setState(() => messages.remove(m));
                } else {
                  sync(context, () async {
                    await api('messages/${m.$3}/delete', {});
                    await load();
                  });
                }
              }, danger: true),
            if (!mine)
              item('${t(c, 'Block', 'حظر')} ${m.$1}', () async {
                if (await sure(context, t(context, 'Block ${m.$1}?', 'حظر ${m.$1}؟'), t(context, 'Block', 'حظر')) && mounted) {
                  await setBlocked(context, ref.read(storeProvider), m.$1, true);
                }
              }, danger: true),
            if (!mine && m.$3 != null)
              item(t(c, 'Report message', 'الإبلاغ عن الرسالة'),
                  () => sync(context, () => api('messages/${m.$3}/report', {})), danger: true),
          ],
          cancelButton: CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(storeProvider).user;
    Widget action(String label, String path, bool leave) => CupertinoButton(
        onPressed: () async {
          if (path == 'block' && !await sure(context, t(context, 'Block this conversation?', 'هل تريد حظر هذه المحادثة؟'), label)) return;
          if (!context.mounted) return;
          await sync(context, () async {
              await api('dms/${dm!['id']}/$path', {});
              if (!context.mounted) return;
              leave ? Navigator.pop(context) : setState(() => request = false);
            });
        },
        child: Text(label));
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
          middle: Text(widget.title),
          trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => setState(() => find = find == null ? '' : null),
              child: const Icon(CupertinoIcons.search, semanticLabel: 'Search chat'))),
      child: SafeArea(child: Column(children: [
        if (find != null)
          Padding(padding: const EdgeInsets.all(8),
              child: CupertinoSearchTextField(autofocus: true, onChanged: (v) => setState(() => find = v.toLowerCase()))),
        if (pinned != null)
          Row(children: [
            const SizedBox(width: 16),
            const Icon(CupertinoIcons.pin_fill, size: 16, color: yellow),
            const SizedBox(width: 8),
            Expanded(child: Text(pinned!, maxLines: 1, overflow: TextOverflow.ellipsis)),
            CupertinoButton(onPressed: () => pin(null), child: const Icon(CupertinoIcons.xmark, size: 16, semanticLabel: 'Unpin')),
          ]),
        if (dm != null) Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (request) action(t(context, 'Accept', 'قبول'), 'accept', false),
          action(t(context, 'Block', 'حظر'), 'block', true),
        ]),
        if (online && widget.room.startsWith('dm:') && !request) ...[
          if (seen != null)
            Text('${t(context, 'Last seen', 'آخر ظهور')} ${seen.toString().substring(0, 16)}',
                style: const TextStyle(fontSize: 12, color: CupertinoColors.systemGrey)),
          CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: pickVanish,
              child: Text('⏳ ${t(context, 'Disappearing', 'الاختفاء')}: ${vanishName(context, vanishHours)}',
                  style: const TextStyle(fontSize: 13))),
        ],
        Expanded(child: messages.isEmpty
            ? const Center(child: Bloop(mood: Mood.sleepy))
            : ListView(reverse: true, padding: const EdgeInsets.all(12), children: [
                for (final m in messages.where((m) =>
                    !ref.watch(storeProvider).blocked.contains(m.$1) && (find == null || m.$2.toLowerCase().contains(find!))))
                  Align(
                    alignment: m.$1 == me ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                    child: GestureDetector(
                      onDoubleTap: () => react(m, '❤️'),
                      onLongPress: () => actions(m, m.$1 == me),
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: violet.withValues(alpha: m.$1 == me ? .45 : .25), borderRadius: BorderRadius.circular(18)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          if (m.$4.isNotEmpty)
                            Text('↩ ${m.$4}', maxLines: 2, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: teal, fontSize: 12)),
                          // A message that is exactly ":name:" of a known sticker is drawn as one.
                          if (ribbo.any((n) => m.$2 == ':$n:')) ...[
                            if (m.$1 != me) Text(m.$1),
                            Sticker(m.$2.substring(1, m.$2.length - 1), size: 140),
                          ] else if (_picture.hasMatch(m.$2)) ...[
                            if (m.$1 != me) Text(m.$1),
                            SizedBox(width: 240, child: PostImage(_picture.firstMatch(m.$2)![1]!)),
                          ] else if (parsePlace(m.$2) case final place?) ...[
                            if (m.$1 != me) Text(m.$1),
                            PlaceBubble(place.lat, place.lng),
                          ] else if (parseFile(m.$2) case final file?) ...[
                            if (m.$1 != me) Text(m.$1),
                            FileBubble(file.id, file.label),
                          ] else
                            Text(m.$1 == me ? m.$2 : '${m.$1}: ${m.$2}'),
                          if (hasShortLink(m.$2)) const LinkWarning(),
                          if (editedIds.contains(m.$3))
                            Text(t(context, 'edited', 'مُعدّلة'),
                                style: const TextStyle(fontSize: 12, color: CupertinoColors.systemGrey)),
                          if (m.$6.isNotEmpty) Text(m.$6, style: const TextStyle(fontSize: 15)),
                          Text(m.$5, style: const TextStyle(fontSize: 10, color: CupertinoColors.systemGrey)),
                        ]),
                      ),
                    ),
                  ),
                // The list is reversed, so the last child sits at the top.
                if (more && find == null)
                  CupertinoButton(
                      onPressed: () {
                        take += 100;
                        load();
                      },
                      child: Text(t(context, 'Older messages', 'رسائل أقدم'))),
              ])),
        if (lastMine != null && readUntil != null && !readUntil!.isBefore(lastMine!))
          Text(t(context, 'Read ✓✓', 'تمت القراءة ✓✓'), style: const TextStyle(fontSize: 12, color: teal)),
        if (typist != null) const BloopArt('typing', size: 56),
        if (typist != null) TypingBubbles(typist!),
        if (replying != null)
          Row(children: [
            const SizedBox(width: 16),
            Expanded(child: Text('↩ ${replying!.$1}: ${replying!.$2}', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: teal))),
            CupertinoButton(onPressed: () => setState(() => replying = null),
                child: const Icon(CupertinoIcons.xmark_circle_fill, semanticLabel: 'Cancel reply')),
          ]),
        if (!request) Padding(padding: const EdgeInsets.all(8), child: CupertinoTextField(
            controller: input, onSubmitted: send, onChanged: typed, maxLength: 2000,
            prefix: Row(mainAxisSize: MainAxisSize.min, children: [
              CupertinoButton(
                  padding: const EdgeInsets.all(8),
                  onPressed: () async {
                    final name = await pickSticker(context);
                    if (name != null && mounted) await send(':$name:');
                  },
                  child: const Icon(CupertinoIcons.smiley, semanticLabel: 'Stickers')),
              if (online)
                CupertinoButton(
                    padding: const EdgeInsets.all(8),
                    onPressed: () => sync(context, () async {
                          final name = await uploadImage();
                          if (name != null && mounted) await send('[img:$name]');
                        }),
                    child: Icon(CupertinoIcons.photo, semanticLabel: t(context, 'Send a picture', 'إرسال صورة'))),
              if (online)
                CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => sync(context, () async {
                          final message = await pickPlace(context);
                          if (message != null && mounted) await send(message);
                        }),
                    child: Icon(CupertinoIcons.location, semanticLabel: t(context, 'Send location', 'إرسال موقعك'))),
              if (online)
                CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => sync(context, () async {
                          final message = await pickAndUploadFile();
                          if (message != null && mounted) await send(message);
                        }),
                    child: Icon(CupertinoIcons.paperclip, semanticLabel: t(context, 'Send a file', 'إرسال ملف'))),
            ]),
            suffix: CupertinoButton(onPressed: () => send(input.text), child: Icon(CupertinoIcons.paperplane_fill, semanticLabel: t(context, 'Send', 'إرسال'))))),
      ])),
    );
  }
}

/// Three bubbles rising in turn.
class TypingBubbles extends StatelessWidget {
  const TypingBubbles(this.name, {super.key});
  final String name;
  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        label: '$name ${t(context, 'is typing', 'يكتب الآن')}',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(children: [
            Text(name, style: const TextStyle(color: violet, fontSize: 13)),
            const SizedBox(width: 8),
            Loop(builder: (v) => Row(children: [
                  for (var i = 0; i < 3; i++)
                    Transform.translate(
                      offset: Offset(0, -4 * max(0, sin((v - i * .18) * 2 * pi))),
                      child: Container(width: 8, height: 8, margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: const BoxDecoration(color: teal, shape: BoxShape.circle)),
                    ),
                ])),
          ]),
        ),
      );
}

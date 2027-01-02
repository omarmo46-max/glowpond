import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'device.dart';
import 'models.dart';
import 'community.dart';
import 'motion.dart';
import 'theme.dart';

/// Every way of sharing a post, in one sheet.
Future<void> showShare(BuildContext context, Store s, Post p) async {
  final id = p.id;
  final text = '🐸 Glowpond · p/${p.pond}\n${p.author}: ${p.text}${id == null ? '' : '\n${postLink(id)}'}';
  final items = <(String, IconData, String)>[
    if (online && id != null && s.user != null) ('chat', CupertinoIcons.paperplane, t(context, 'Send in chat', 'إرسال في الدردشة')),
    if (online && id != null && s.user != null && p.pond != profilePond) ('repost', CupertinoIcons.repeat, t(context, 'Repost', 'إعادة نشر')),
    if (id != null) ('link', CupertinoIcons.link, t(context, 'Copy link', 'انسخ الرابط')),
    if (id != null) ('qr', CupertinoIcons.qrcode, t(context, 'QR code', 'رمز QR')),
    ('whatsapp', CupertinoIcons.chat_bubble_2, t(context, 'WhatsApp', 'واتساب')),
    ('telegram', CupertinoIcons.location_north, t(context, 'Telegram', 'تليجرام')),
    ('copy', CupertinoIcons.doc_on_doc, t(context, 'Copy text', 'انسخ النص')),
  ];
  final pick = await showCupertinoModalPopup<String>(
      context: context,
      builder: (c) => CupertinoActionSheet(
            title: Text(t(c, 'Share post', 'شارك المنشور')),
            actions: [
              for (final (key, icon, label) in items)
                CupertinoActionSheetAction(
                    onPressed: () => Navigator.pop(c, key),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, size: 20), const SizedBox(width: 10), Text(label)])),
            ],
            cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
          ));
  if (pick == null || !context.mounted) return;
  switch (pick) {
    case 'link':
      await copyPostLink(context, id!);
    case 'qr':
      await showPostQr(context, id!);
    case 'repost':
      repost(context, s, p);
    case 'copy':
      await Clipboard.setData(ClipboardData(text: p.text));
      if (context.mounted) toast(context, t(context, 'Copied ✓', 'تم النسخ ✓'));
    case 'chat':
      await _toChat(context, text);
    default:
      final url = pick == 'whatsapp'
          ? Uri.https('wa.me', '/', {'text': text})
          : Uri.https('t.me', '/share/url', {'url': postLink(id ?? ''), 'text': text});
      final ok = await launchUrl(url, mode: LaunchMode.externalApplication).catchError((_) => false);
      if (!ok && context.mounted) toast(context, t(context, 'Could not open the app.', 'تعذر فتح التطبيق.'));
  }
}

Future<void> _toChat(BuildContext context, String text) async {
  var name = '';
  final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (c) => CupertinoAlertDialog(
            title: Text(t(c, 'Send to', 'إرسال إلى')),
            content: CupertinoTextField(placeholder: t(c, 'Username', 'اسم المستخدم'), onChanged: (v) => name = v.trim()),
            actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(c, false), child: Text(t(c, 'Cancel', 'إلغاء'))),
              CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(c, true), child: Text(t(c, 'Send', 'إرسال'))),
            ],
          ));
  if (ok != true || name.isEmpty || !context.mounted) return;
  await sync(context, () async {
    final r = await api('dms/${Uri.encodeComponent(name)}', {});
    await api('chat/dm:${r['id']}', {'text': text});
    if (context.mounted) toast(context, t(context, 'Sent ✓', 'تم الإرسال ✓'));
  });
}

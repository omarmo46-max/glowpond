import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'motion.dart';
import 'theme.dart';

/// Sends a complaint to the admins.
Future<void> sendFeedback(BuildContext context) async {
  final field = TextEditingController();
  final send = await showCupertinoDialog<bool>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
            title: Text(t(d, 'Complaint or suggestion', 'شكوى أو اقتراح')),
            content: CupertinoTextField(controller: field, minLines: 3, maxLines: 6, maxLength: 1000),
            actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(t(d, 'Cancel', 'إلغاء'))),
              CupertinoDialogAction(onPressed: () => Navigator.pop(d, true), child: Text(t(d, 'Send', 'إرسال'))),
            ],
          ));
  if (send != true || !context.mounted) return;
  if (field.text.trim().length < 5) {
    return toast(context, t(context, 'Write at least 5 characters', 'اكتب 5 أحرف على الأقل'));
  }
  await sync(context, () async {
    await api('feedback', {'text': field.text.trim()});
    if (context.mounted) toast(context, t(context, 'Sent. Thank you.', 'وصلت، شكراً.'));
  });
}

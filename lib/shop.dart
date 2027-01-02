import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'models.dart';
import 'rank.dart';
import 'theme.dart';

/// True when the item can be used now; otherwise offers to unlock it. The server checks again on send.
Future<bool> ensureUnlocked(BuildContext context, String item) async {
  if (Store.demo) return true;
  try {
    var s = await api('shop');
    while (context.mounted) {
      final found = (s['items'] as List).where((i) => i['item'] == item);
      if (found.isEmpty || found.first['left'] > 0) return true;
      final i = found.first;
      final sticker = item.startsWith('sticker:');
      final have = s[sticker ? 'score' : 'glow'];
      final unit = sticker ? t(context, 'activity', 'نشاط') : 'Glow';
      final high = have >= i['level'], rich = s['points'] >= i['cost'];
      final choice = await showCupertinoDialog<String>(
          context: context,
          builder: (c) => CupertinoAlertDialog(
                title: Text(t(c, 'Locked 🔒', 'مقفول 🔒')),
                content: Text(t(c, 'Needs ${i['level']} $unit (you have $have).\n${i['cost']} points for ${i['uses']} uses (you have ${s['points']}).',
                    'محتاج ${i['level']} $unit (معاك $have).\n${i['cost']} نقطة مقابل ${i['uses']} استخدام (معاك ${s['points']}).')),
                actions: [
                  if (high && rich) CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(c, 'buy'), child: Text(t(c, 'Unlock', 'افتح'))),
                  if (s['canClaim'] == true) CupertinoDialogAction(onPressed: () => Navigator.pop(c, 'daily'), child: Text(t(c, 'Daily ${s['daily']} points', 'هدية اليوم ${s['daily']} نقطة'))),
                  CupertinoDialogAction(onPressed: () => Navigator.pop(c), child: Text(t(c, 'Close', 'إغلاق'))),
                ],
              ));
      if (choice == null) return false;
      s = await api('shop/$choice', choice == 'buy' ? {'item': item} : {});
      if (choice == 'buy' && context.mounted) await celebrate(context, item.split(':').last.replaceAll('_', ' '));
    }
  } catch (e) {
    debugPrint('$e');
    if (context.mounted) toast(context, t(context, 'Something went wrong. Try again.', 'حصل خطأ. حاول تاني.'));
  }
  return false;
}

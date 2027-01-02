import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'theme.dart';
import 'welcome.dart';

/// Asks the person to prove the account is theirs before a sensitive change:
/// the password, or the Google/Apple account linked to it. Null when cancelled.
Future<Map<String, String>?> askProof(BuildContext context,
    {required String title, String? message, required String action, bool destructive = false}) async {
  var links = const {};
  try {
    links = await api('links') as Map;
  } catch (e) {
    // The password still works when the list cannot be loaded.
    debugPrint('$e');
  }
  if (!context.mounted) return null;
  var password = '';
  final choice = await showCupertinoDialog<String>(
      context: context,
      builder: (c) => CupertinoAlertDialog(
            title: Text(title),
            content: Column(children: [
              if (message != null) Text(message),
              const SizedBox(height: 8),
              CupertinoTextField(obscureText: true, placeholder: t(c, 'Password', 'كلمة المرور'), onChanged: (v) => password = v),
            ]),
            actions: [
              CupertinoDialogAction(
                  isDestructiveAction: destructive, onPressed: () => Navigator.pop(c, 'password'), child: Text(action)),
              if (links['google'] == true && googleWorksHere)
                CupertinoDialogAction(
                    isDestructiveAction: destructive,
                    onPressed: () => Navigator.pop(c, 'google'),
                    child: Text(t(c, '$action with Google', '$action بحساب Google'))),
              if (links['apple'] == true && appleWorksHere)
                CupertinoDialogAction(
                    isDestructiveAction: destructive,
                    onPressed: () => Navigator.pop(c, 'apple'),
                    child: Text(t(c, '$action with Apple', '$action بحساب Apple'))),
              CupertinoDialogAction(onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
            ],
          ));
  if (choice == null) return null;
  if (choice == 'password') return password.isEmpty ? null : {'password': password};
  try {
    final token = await (choice == 'google' ? googleToken() : appleToken());
    return token == null ? null : {'provider': choice, 'idToken': token};
  } catch (e) {
    // Closing the provider's sheet throws on some platforms.
    debugPrint('$e');
    return null;
  }
}

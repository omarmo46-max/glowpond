import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'models.dart';
import 'theme.dart';

/// Accounts signed in on this device.
class Accounts extends StatefulWidget {
  const Accounts(this.store, {super.key});
  final Store store;
  @override
  State<Accounts> createState() => _AccountsState();
}

class _AccountsState extends State<Accounts> {
  List<String> names = [];

  @override
  void initState() {
    super.initState();
    savedAccounts().then((a) {
      if (mounted) setState(() => names = a.keys.toList()..sort());
    });
  }

  Future<void> go(String? name) async {
    // Leave every page of the old account before its data is cleared.
    Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
    await switchAccount(widget.store, name);
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Accounts', 'الحسابات'))),
        child: SafeArea(child: ListView(children: [
          for (final n in names)
            CupertinoListTile(
                title: Text(n),
                trailing: n == widget.store.user ? const Icon(CupertinoIcons.check_mark) : null,
                onTap: n == widget.store.user ? null : () => go(n)),
          CupertinoListTile(
              leading: const Icon(CupertinoIcons.add),
              title: Text(t(context, 'Add an account', 'أضف حساباً')),
              onTap: () => go(null)),
        ])),
      );
}

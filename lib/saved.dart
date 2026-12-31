import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'bloop.dart';
import 'theme.dart';

const _vault = FlutterSecureStorage();

/// Saved messages live on this device, separately for each account.
Future<List<String>> savedMessages(String user) async {
  try {
    final raw = await _vault.read(key: 'saved_$user');
    return raw == null ? [] : List<String>.from(jsonDecode(raw) as List);
  } catch (e) {
    debugPrint('$e');
    return [];
  }
}

Future<void> keepMessages(String user, List<String> list) async {
  try {
    await _vault.write(key: 'saved_$user', value: jsonEncode(list.take(200).toList()));
  } catch (e) {
    debugPrint('$e');
  }
}

class SavedMessages extends StatefulWidget {
  const SavedMessages(this.user, {super.key});
  final String user;
  @override
  State<SavedMessages> createState() => _SavedState();
}

class _SavedState extends State<SavedMessages> {
  var list = <String>[];

  @override
  void initState() {
    super.initState();
    savedMessages(widget.user).then((v) {
      if (mounted) setState(() => list = v);
    });
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Saved messages', 'الرسائل المحفوظة'))),
        child: SafeArea(child: list.isEmpty
            ? const Center(child: Bloop(mood: Mood.sleepy))
            : ListView(children: [
                for (var i = 0; i < list.length; i++)
                  SavedRow(list[i], onRemove: () {
                    setState(() => list.removeAt(i));
                    keepMessages(widget.user, list);
                  }),
              ])),
      );
}

/// One saved message with its remove button.
class SavedRow extends StatelessWidget {
  const SavedRow(this.text, {super.key, required this.onRemove});
  final String text;
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context) => CupertinoListTile(
        title: Text(text, maxLines: 4),
        trailing: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: onRemove,
            child: const Icon(CupertinoIcons.delete, semanticLabel: 'Remove')),
      );
}

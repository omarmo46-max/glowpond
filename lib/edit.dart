import 'package:flutter/cupertino.dart';
import 'effects.dart';
import 'models.dart';
import 'theme.dart';

/// Edits a post or comment. Effects on untouched words stay where they are.
/// [save] returns false to keep the page open, so nothing typed is lost.
class EditText extends StatefulWidget {
  const EditText(this.text, this.spans, {super.key, required this.save});
  final String text;
  final List<Span> spans;
  final Future<bool> Function(String text, List<Span> spans) save;
  @override
  State<EditText> createState() => _EditTextState();
}

class _EditTextState extends State<EditText> {
  late final input = TextEditingController(text: widget.text);
  late var old = widget.text;
  late var spans = [...widget.spans];
  var busy = false;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> done() async {
    setState(() => busy = true);
    final ok = await widget.save(input.text, spans);
    if (!mounted) return;
    setState(() => busy = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(
          middle: Text(t(context, 'Edit', 'تعديل')),
          trailing: CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: busy || input.text.trim().isEmpty ? null : done,
              child: Text(t(context, 'Save', 'حفظ'))),
        ),
        child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
          CupertinoTextField(
              controller: input,
              maxLines: 8,
              onChanged: (now) => setState(() {
                    spans = shiftSpans(old, now, spans);
                    old = now;
                  })),
          const SizedBox(height: 12),
          FxText(input.text, spans),
        ])),
      );
}

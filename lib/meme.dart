import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'theme.dart';

const _templates = ['happy', 'sad', 'party', 'sleepy', 'wink', 'lost', 'frozen', 'pipe'];

/// A meme from the app's own art with a line above and below. Null if cancelled.
Future<Uint8List?> makeMeme(BuildContext context) => Navigator.of(context, rootNavigator: true)
    .push(CupertinoPageRoute<Uint8List>(builder: (_) => const _Maker()));

class _Maker extends StatefulWidget {
  const _Maker();
  @override
  State<_Maker> createState() => _MakerState();
}

class _MakerState extends State<_Maker> {
  final board = GlobalKey();
  final top = TextEditingController(), bottom = TextEditingController();
  var chosen = _templates.first, busy = false;

  @override
  void dispose() {
    top.dispose();
    bottom.dispose();
    super.dispose();
  }

  Future<void> done() async {
    setState(() => busy = true);
    FocusScope.of(context).unfocus();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final box = board.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final out = await box.toImage(pixelRatio: 1080 / box.size.width);
    final data = await out.toByteData(format: ui.ImageByteFormat.png);
    out.dispose();
    if (mounted) Navigator.pop(context, data!.buffer.asUint8List());
  }

  /// White text with a dark outline stays readable on any picture.
  Widget line(String value) => Padding(
      padding: const EdgeInsets.all(8),
      child: Text(value, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: CupertinoColors.white, shadows: [
            Shadow(offset: Offset(2, 2), blurRadius: 2), Shadow(offset: Offset(-2, 2), blurRadius: 2),
            Shadow(offset: Offset(2, -2), blurRadius: 2), Shadow(offset: Offset(-2, -2), blurRadius: 2),
          ])));

  @override
  Widget build(BuildContext context) {
    final empty = top.text.trim().isEmpty && bottom.text.trim().isEmpty;
    Widget field(TextEditingController c, String hint) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: CupertinoTextField(controller: c, placeholder: hint, maxLength: 80, onChanged: (_) => setState(() {})));
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(t(context, 'Meme', 'ميم')),
        trailing: CupertinoButton(
            padding: EdgeInsets.zero, onPressed: busy || empty ? null : done, child: Text(t(context, 'Done', 'تم'))),
      ),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        Center(child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: AspectRatio(aspectRatio: 1, child: RepaintBoundary(key: board, child: ColoredBox(
                color: navy,
                child: Stack(fit: StackFit.expand, children: [
                  Image.asset('assets/art/$chosen.webp', fit: BoxFit.contain),
                  Align(alignment: Alignment.topCenter, child: line(top.text)),
                  Align(alignment: Alignment.bottomCenter, child: line(bottom.text)),
                ])))))),
        field(top, t(context, 'Top line', 'السطر العلوي')),
        field(bottom, t(context, 'Bottom line', 'السطر السفلي')),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (i, n) in _templates.indexed)
            CupertinoButton(
                padding: const EdgeInsets.all(2),
                onPressed: () => setState(() => chosen = n),
                child: Semantics(
                    selected: chosen == n,
                    label: t(context, 'Template ${i + 1}', 'قالب ${i + 1}'),
                    child: DecoratedBox(
                        decoration: BoxDecoration(border: Border.all(width: 2, color: chosen == n ? teal : CupertinoColors.transparent)),
                        child: Image.asset('assets/art/$n.webp', width: 64, height: 64)))),
        ]),
      ])),
    );
  }
}

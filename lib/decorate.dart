import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'packs.dart';
import 'stickers.dart';
import 'theme.dart';

/// Lets the person place stickers on a photo. Returns the new image, or null if cancelled.
Future<Uint8List?> decorate(BuildContext context, Uint8List photo) async {
  final image = await decodeImageFromList(photo);
  final size = Size(image.width.toDouble(), image.height.toDouble());
  image.dispose();
  if (!context.mounted) return null;
  return Navigator.of(context, rootNavigator: true)
      .push(CupertinoPageRoute<Uint8List>(builder: (_) => _Editor(photo, size)));
}

class _Item {
  _Item(this.name);
  final String name;
  Offset at = Offset.zero;
  double scale = 1, angle = 0;
}

class _Editor extends StatefulWidget {
  const _Editor(this.photo, this.size);
  final Uint8List photo;
  final Size size;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  final board = GlobalKey();
  final items = <_Item>[];
  _Item? chosen;
  var startScale = 1.0, startAngle = 0.0, busy = false;

  Future<void> add() async {
    final name = await pickSticker(context);
    if (name == null || !mounted) return;
    setState(() => items.add(chosen = _Item(name)));
  }

  Future<void> done() async {
    if (items.isEmpty) return Navigator.pop(context, widget.photo);
    setState(() => busy = true);
    final box = board.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final out = await box.toImage(pixelRatio: widget.size.width / box.size.width);
    final data = await out.toByteData(format: ui.ImageByteFormat.png);
    out.dispose();
    if (mounted) Navigator.pop(context, data!.buffer.asUint8List());
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(
          middle: Text(t(context, 'Add stickers', 'أضف ملصقات')),
          trailing: CupertinoButton(padding: EdgeInsets.zero, onPressed: busy ? null : done,
              child: Text(t(context, 'Done', 'تم'))),
        ),
        child: SafeArea(child: Column(children: [
          Expanded(child: Center(child: AspectRatio(
            aspectRatio: widget.size.aspectRatio,
            child: RepaintBoundary(key: board, child: ClipRect(child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(child: Image.memory(widget.photo, fit: BoxFit.fill)),
                for (final item in items)
                  Transform.translate(key: ObjectKey(item), offset: item.at, child: Transform.rotate(
                    angle: item.angle,
                    child: Transform.scale(scale: item.scale, child: GestureDetector(
                      onScaleStart: (_) => setState(() {
                        chosen = item;
                        startScale = item.scale;
                        startAngle = item.angle;
                      }),
                      onScaleUpdate: (d) => setState(() {
                        item.at += d.focalPointDelta;
                        item.scale = (startScale * d.scale).clamp(.3, 4.0);
                        item.angle = startAngle + d.rotation;
                      }),
                      child: Image(image: stickerImage(item.name, true), width: 100, height: 100),
                    )),
                  )),
              ],
            ))),
          ))),
          // Sliders make resize and rotate work with a mouse too.
          if (chosen != null) ...[
            CupertinoSlider(value: chosen!.scale, min: .3, max: 4,
                onChanged: (v) => setState(() => chosen!.scale = v)),
            CupertinoSlider(value: chosen!.angle.clamp(-3.14, 3.14), min: -3.14, max: 3.14,
                onChanged: (v) => setState(() => chosen!.angle = v)),
          ],
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            CupertinoButton(onPressed: add, child: Text(t(context, 'Sticker', 'ملصق'))),
            if (chosen != null)
              CupertinoButton(
                  onPressed: () => setState(() {
                        items.remove(chosen);
                        chosen = null;
                      }),
                  child: Text(t(context, 'Remove', 'حذف'))),
          ]),
        ])),
      );
}

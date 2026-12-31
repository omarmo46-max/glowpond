import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'theme.dart';

/// Crop, rotate, filter, draw and write on a photo. Null if cancelled.
Future<Uint8List?> editPhoto(BuildContext context, Uint8List photo) async {
  final image = await decodeImageFromList(photo);
  final size = Size(image.width.toDouble(), image.height.toDouble());
  image.dispose();
  if (!context.mounted) return null;
  return Navigator.of(context, rootNavigator: true)
      .push(CupertinoPageRoute<Uint8List>(builder: (_) => _PhotoEditor(photo, size)));
}

List<double> _matrix(double r, double g, double b, double shift) =>
    [r, 0, 0, 0, shift, 0, g, 0, 0, shift, 0, 0, b, 0, shift, 0, 0, 0, 1, 0];

final _filters = <(String, String, List<double>?)>[
  ('Original', 'الأصل', null),
  ('Mono', 'أبيض وأسود', const [
    .21, .72, .07, 0, 0, .21, .72, .07, 0, 0, .21, .72, .07, 0, 0, 0, 0, 0, 1, 0
  ]),
  ('Warm', 'دافئ', _matrix(1.12, 1.02, .88, 0)),
  ('Cool', 'بارد', _matrix(.9, 1, 1.14, 0)),
  ('Bright', 'فاتح', _matrix(1, 1, 1, 28)),
  ('Contrast', 'تباين', _matrix(1.3, 1.3, 1.3, -38)),
];

const _colors = [CupertinoColors.white, CupertinoColors.black, pink, teal, CupertinoColors.systemYellow];

class _PhotoEditor extends StatefulWidget {
  const _PhotoEditor(this.photo, this.size);
  final Uint8List photo;
  final Size size;
  @override
  State<_PhotoEditor> createState() => _PhotoEditorState();
}

class _PhotoEditorState extends State<_PhotoEditor> {
  final board = GlobalKey();
  final words = TextEditingController();
  final strokes = <(Color, List<Offset>)>[];
  var turns = 0, filter = 0, color = 0, drawing = false, busy = false;
  double? ratio; // null keeps the photo's own shape
  var focus = Alignment.center;
  var textAt = Offset.zero;

  @override
  void dispose() {
    words.dispose();
    super.dispose();
  }

  Size get turned => turns.isOdd ? widget.size.flipped : widget.size;
  bool get changed => turns != 0 || filter != 0 || ratio != null || strokes.isNotEmpty || words.text.trim().isNotEmpty;

  Future<void> done() async {
    if (!changed) return Navigator.pop(context, widget.photo);
    setState(() => busy = true);
    FocusScope.of(context).unfocus();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final box = board.currentContext!.findRenderObject() as RenderRepaintBoundary;
    // Export at the cropped size of the original, never upscaled past 1600.
    final shape = ratio ?? turned.aspectRatio;
    final width = (turned.aspectRatio > shape ? turned.height * shape : turned.width).clamp(1.0, 1600.0);
    final out = await box.toImage(pixelRatio: width / box.size.width);
    final data = await out.toByteData(format: ui.ImageByteFormat.png);
    out.dispose();
    if (mounted) Navigator.pop(context, data!.buffer.asUint8List());
  }

  @override
  Widget build(BuildContext context) {
    Widget picture = Image.memory(widget.photo, fit: BoxFit.fill);
    final matrix = _filters[filter].$3;
    if (matrix != null) picture = ColorFiltered(colorFilter: ColorFilter.matrix(matrix), child: picture);
    Widget chip(String label, bool on, VoidCallback? f) => CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        onPressed: f,
        child: Text(on ? '✓ $label' : label));
    // Drawn lines are placed on the current crop, so the shape is fixed while they exist.
    final fixed = strokes.isNotEmpty;
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(t(context, 'Edit photo', 'تعديل الصورة')),
        trailing: CupertinoButton(
            padding: EdgeInsets.zero, onPressed: busy ? null : done, child: Text(t(context, 'Done', 'تم'))),
      ),
      child: SafeArea(child: Column(children: [
        Expanded(child: Center(child: AspectRatio(
          aspectRatio: ratio ?? turned.aspectRatio,
          child: GestureDetector(
            onPanStart: (d) {
              if (drawing) setState(() => strokes.add((_colors[color], [d.localPosition])));
            },
            onPanUpdate: (d) => setState(() {
              if (drawing) {
                strokes.last.$2.add(d.localPosition);
              } else if (words.text.trim().isNotEmpty) {
                textAt += d.delta;
              } else if (ratio != null) {
                focus = Alignment((focus.x - d.delta.dx / 100).clamp(-1.0, 1.0), (focus.y - d.delta.dy / 100).clamp(-1.0, 1.0));
              }
            }),
            child: RepaintBoundary(key: board, child: ClipRect(child: Stack(fit: StackFit.expand, children: [
              FittedBox(
                  fit: BoxFit.cover,
                  alignment: focus,
                  child: SizedBox(
                      width: turned.width,
                      height: turned.height,
                      child: RotatedBox(quarterTurns: turns, child: picture))),
              CustomPaint(painter: _Ink(strokes)),
              if (words.text.trim().isNotEmpty)
                Center(child: Transform.translate(
                    offset: textAt,
                    child: Text(words.text, textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: _colors[color],
                            shadows: const [Shadow(blurRadius: 4)])))),
            ]))),
          ),
        ))),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          chip(t(context, 'Rotate', 'تدوير'), false, fixed ? null : () => setState(() => turns = (turns + 1) % 4)),
          for (final (label, value) in [(t(context, 'Full', 'كاملة'), null), ('1:1', 1.0), ('4:5', .8), ('16:9', 16 / 9)])
            chip(label, ratio == value, fixed ? null : () => setState(() {
                  ratio = value;
                  focus = Alignment.center;
                })),
        ])),
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
          for (final (i, f) in _filters.indexed)
            chip(t(context, f.$1, f.$2), filter == i, () => setState(() => filter = i)),
        ])),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          chip(t(context, 'Draw', 'رسم'), drawing, () => setState(() => drawing = !drawing)),
          if (strokes.isNotEmpty) chip(t(context, 'Undo', 'تراجع'), false, () => setState(() => strokes.removeLast())),
          for (final (i, c) in _colors.indexed)
            CupertinoButton(
                padding: const EdgeInsets.all(6),
                onPressed: () => setState(() => color = i),
                child: Icon(color == i ? CupertinoIcons.largecircle_fill_circle : CupertinoIcons.circle_fill,
                    color: c, semanticLabel: t(context, 'Color ${i + 1}', 'لون ${i + 1}'))),
        ]),
        Padding(
            padding: const EdgeInsets.all(8),
            child: CupertinoTextField(controller: words, maxLength: 60, onChanged: (_) => setState(() {}),
                placeholder: t(context, 'Text on the photo, drag to move it', 'كتابة على الصورة، اسحبها لتحريكها'))),
      ])),
    );
  }
}

class _Ink extends CustomPainter {
  _Ink(this.strokes);
  final List<(Color, List<Offset>)> strokes;
  @override
  void paint(Canvas canvas, Size size) {
    for (final (color, points) in strokes) {
      final brush = Paint()
        ..color = color
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (points.length == 1) {
        canvas.drawCircle(points.first, 2.5, brush..style = PaintingStyle.fill);
        continue;
      }
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, brush);
    }
  }

  @override
  bool shouldRepaint(_Ink old) => true;
}

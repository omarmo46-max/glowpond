import 'package:flutter/cupertino.dart';
import 'theme.dart';

final _seen = Expando<bool>();

/// Slides and fades a card in, only the first time [id] is shown.
class Appear extends StatelessWidget {
  const Appear(this.id, {super.key, required this.child});
  final Object id;
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: _seen[id] == true || still(context) ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        onEnd: () => _seen[id] = true,
        child: child,
        builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 24 * (1 - v)), child: c)),
      );
}

/// Shrinks a little while a finger is on it, like iOS cards.
class Press extends StatefulWidget {
  const Press({super.key, required this.child});
  final Widget child;
  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  var down = false;
  void press(bool v) {
    if (mounted && down != v) setState(() => down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => press(true),
        onPointerUp: (_) => press(false),
        onPointerCancel: (_) => press(false),
        child: AnimatedScale(
            scale: down && !still(context) ? .985 : 1,
            duration: const Duration(milliseconds: 120),
            child: widget.child),
      );
}

OverlayEntry? _toast;

/// A short message that drops in from the top and leaves by itself.
void toast(BuildContext context, String message) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final quick = still(context);
  final style = CupertinoTheme.of(context).textTheme.textStyle.copyWith(fontSize: 15, color: navy);
  _toast?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
      builder: (c) => Positioned(
            top: MediaQuery.paddingOf(c).top + 8, left: 24, right: 24,
            child: IgnorePointer(child: TweenAnimationBuilder<double>(
              // 0..1 over two seconds: enter, stay, leave.
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(seconds: 2),
              onEnd: () {
                if (_toast == entry) {
                  entry.remove();
                  _toast = null;
                }
              },
              builder: (_, v, __) {
                final shown = quick ? 1.0 : (v < .5 ? v * 8 : (1 - v) * 8).clamp(0.0, 1.0);
                return Opacity(opacity: shown, child: Transform.translate(
                    offset: Offset(0, -20 * (1 - shown)),
                    child: Center(child: Semantics(liveRegion: true, child: DecoratedBox(
                        decoration: BoxDecoration(color: teal, borderRadius: BorderRadius.circular(20)),
                        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            child: Text(message, style: style)))))));
              },
            )),
          ));
  _toast = entry;
  overlay.insert(entry);
}

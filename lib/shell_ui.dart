import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'theme.dart';

/// Tabs with a floating, frosted pill bar. Each tab keeps its own navigation stack.
/// Counts taps on Home while it is already open, so the feed can scroll up.
final homeTop = ValueNotifier(0);

class FloatingTabs extends StatefulWidget {
  const FloatingTabs({super.key, required this.items, required this.pages});
  final List<(IconData, String)> items;
  final List<Widget> pages;
  @override
  State<FloatingTabs> createState() => _TabsState();
}

class _TabsState extends State<FloatingTabs> {
  var index = 0;
  final opened = <int>{0};
  late final keys = [for (final _ in widget.pages) GlobalKey<NavigatorState>()];

  void select(int n) {
    // Tapping the open tab again goes back to its first page.
    if (n == index) {
      final nav = keys[n].currentState;
      if (n == 0 && !(nav?.canPop() ?? false)) homeTop.value++;
      nav?.popUntil((r) => r.isFirst);
    }
    setState(() {
      index = n;
      opened.add(n);
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final theme = CupertinoTheme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final typing = media.viewInsets.bottom > 0;
    final muted = CupertinoColors.systemGrey.resolveFrom(context);
    return ColoredBox(
      color: theme.scaffoldBackgroundColor,
      child: Stack(children: [
        MediaQuery(
          data: media.copyWith(padding: media.padding.copyWith(bottom: media.padding.bottom + (typing ? 0 : 76))),
          child: Stack(children: [
            for (final (n, page) in widget.pages.indexed)
              if (opened.contains(n))
                Offstage(
                    offstage: n != index,
                    child: TickerMode(enabled: n == index, child: CupertinoTabView(navigatorKey: keys[n], builder: (_) => page))),
          ]),
        ),
        if (!typing)
          Positioned(
            left: 12,
            right: 12,
            bottom: media.padding.bottom + 10,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(32)),
                  boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 24, offset: Offset(0, 8))]),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                        color: theme.barBackgroundColor.withValues(alpha: .72),
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(color: (dark ? CupertinoColors.white : CupertinoColors.black).withValues(alpha: .08))),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Row(children: [
                        for (final (n, item) in widget.items.indexed)
                          Expanded(
                            child: Semantics(
                              button: true,
                              selected: n == index,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => select(n),
                                child: AnimatedContainer(
                                  duration: Duration(milliseconds: still(context) ? 0 : 200),
                                  padding: const EdgeInsets.symmetric(vertical: 5),
                                  decoration: BoxDecoration(
                                      color: (dark ? CupertinoColors.white : CupertinoColors.black).withValues(alpha: n == index ? .12 : 0),
                                      borderRadius: BorderRadius.circular(26)),
                                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                                    Icon(item.$1, size: 22, color: n == index ? theme.primaryColor : muted),
                                    Text(item.$2,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.textStyle.copyWith(fontSize: 10.5, fontWeight: FontWeight.w700, color: n == index ? theme.primaryColor : muted)),
                                  ]),
                                ),
                              ),
                            ),
                          ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

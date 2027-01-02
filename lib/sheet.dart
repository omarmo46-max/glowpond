import 'package:flutter/cupertino.dart';
import 'theme.dart';

/// A bottom sheet with a title, a close button and one icon row per choice.
Future<String?> pickSheet(BuildContext context, String title, List<(String key, IconData icon, String label)> rows,
        {String? selected, Set<String> danger = const {}}) =>
    showCupertinoModalPopup<String>(
        context: context,
        builder: (c) => Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * .75),
              decoration: BoxDecoration(
                  color: CupertinoTheme.of(c).scaffoldBackgroundColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
              child: DefaultTextStyle(
                style: CupertinoTheme.of(c).textTheme.textStyle,
                child: SafeArea(
                    top: false,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 8, 0),
                          child: Row(children: [
                            Expanded(child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                            CupertinoButton(
                                onPressed: () => Navigator.pop(c),
                                child: Icon(CupertinoIcons.xmark_circle_fill, semanticLabel: t(c, 'Close', 'إغلاق'))),
                          ])),
                      Flexible(
                          child: ListView(shrinkWrap: true, children: [
                        for (final (key, icon, label) in rows)
                          CupertinoButton(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                              onPressed: () => Navigator.pop(c, key),
                              child: Builder(builder: (_) {
                                final color = danger.contains(key)
                                    ? CupertinoColors.systemRed
                                    : CupertinoTheme.of(c).textTheme.textStyle.color;
                                return Row(children: [
                                  Icon(icon, size: 22, color: color),
                                  const SizedBox(width: 16),
                                  Expanded(child: Text(label, textAlign: TextAlign.start, style: TextStyle(color: color, fontSize: 17))),
                                  if (key == selected) const Icon(CupertinoIcons.checkmark_alt),
                                ]);
                              })),
                      ])),
                    ])),
              ),
            ));

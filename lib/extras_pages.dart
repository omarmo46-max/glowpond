import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'browse.dart';
import 'feed.dart';
import 'models.dart';
import 'theme.dart';
import 'words.dart';

void _push(BuildContext context, Widget page) => Navigator.of(context, rootNavigator: true)
    .push(CupertinoPageRoute<void>(builder: (_) => page));

/// Ready-made starting points for a new post.
class Templates extends StatelessWidget {
  const Templates({super.key});

  @override
  Widget build(BuildContext context) {
    final templates = {
      t(context, 'Question', 'سؤال'): t(context, 'Question: \n\nWhat I already tried: ', 'سؤالي: \n\nما جرّبته: '),
      t(context, 'Review', 'تقييم'): t(context, 'Review of: \nWhat I liked: \nWhat I did not: \nRating: /10', 'تقييم: \nما أعجبني: \nما لم يعجبني: \nالدرجة: /10'),
      t(context, 'Guide', 'شرح'): t(context, 'How to: \n1. \n2. \n3. ', 'كيف: \n1. \n2. \n3. '),
      t(context, 'Introduce yourself', 'عرّف نفسك'): t(context, 'Hi! I am \nI love \n#introductions', 'أهلاً! أنا \nأحب \n#تعارف'),
    };
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Post templates', 'قوالب المنشورات'))),
      child: SafeArea(child: ListView(children: [
        for (final e in templates.entries)
          CupertinoListTile(
              title: Text(e.key),
              trailing: const CupertinoListTileChevron(),
              onTap: () => _push(context, Composer(initialText: e.value))),
      ])),
    );
  }
}

/// First steps for new people, ticked from what they actually did.
Map<String, bool> missions(Store s) => {
      'join': s.joined.isNotEmpty,
      'open': s.read.isNotEmpty,
      'follow': s.following.isNotEmpty,
      'save': s.posts.any((p) => p.saved),
    };

/// Badges earned from activity on this account.
Set<String> earnedBadges({required int streakDays, required int joined, required int followed, required int opened}) => {
      if (streakDays >= 3) 'streak3',
      if (streakDays >= 30) 'streak30',
      if (joined >= 3) 'explorer',
      if (followed >= 5) 'social',
      if (opened >= 50) 'reader',
    };

class Achievements extends ConsumerWidget {
  const Achievements({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    final done = missions(s);
    final earned = earnedBadges(
        streakDays: streak(s.days, DateTime.now()), joined: s.joined.length, followed: s.following.length, opened: s.read.length);
    final missionNames = {
      'join': t(context, 'Join a pond', 'انضم لبركة'),
      'open': t(context, 'Open a post', 'افتح منشوراً'),
      'follow': t(context, 'Follow someone', 'تابع شخصاً'),
      'save': t(context, 'Save a post', 'احفظ منشوراً'),
    };
    final badges = {
      'streak3': ('🔥', t(context, '3 days in a row', '3 أيام متتالية')),
      'streak30': ('🏆', t(context, '30 days in a row', '30 يوماً متتالياً')),
      'explorer': ('🧭', t(context, 'Joined 3 ponds', 'الانضمام إلى 3 برك')),
      'social': ('🤝', t(context, 'Following 5 people', 'متابعة 5 أشخاص')),
      'reader': ('📚', t(context, 'Opened 50 posts', 'فتح 50 منشوراً')),
    };
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Missions and badges', 'المهام والشارات'))),
      child: SafeArea(child: ListView(children: [
        CupertinoListSection.insetGrouped(header: Text(t(context, 'First steps', 'الخطوات الأولى')), children: [
          for (final e in missionNames.entries)
            CupertinoListTile(
                title: Text(e.value),
                trailing: Icon(done[e.key]! ? CupertinoIcons.check_mark_circled_solid : CupertinoIcons.circle,
                    color: done[e.key]! ? teal : CupertinoColors.systemGrey)),
        ]),
        CupertinoListSection.insetGrouped(header: Text(t(context, 'Badges', 'الشارات')), children: [
          for (final e in badges.entries)
            CupertinoListTile(
                leading: Opacity(opacity: earned.contains(e.key) ? 1 : .25, child: Text(e.value.$1)),
                title: Text(e.value.$2),
                additionalInfo: Text(earned.contains(e.key) ? t(context, 'Earned', 'حصلت عليها') : t(context, 'Locked', 'مقفولة'))),
        ]),
      ])),
    );
  }
}

/// Ctrl or Cmd + N writes a post, + E opens Explore.
class DesktopShortcuts extends StatelessWidget {
  const DesktopShortcuts({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
        bindings: {
          for (final meta in [true, false]) ...{
            SingleActivator(LogicalKeyboardKey.keyN, meta: meta, control: !meta): () => _push(context, const Composer()),
            SingleActivator(LogicalKeyboardKey.keyE, meta: meta, control: !meta): () => _push(context, const Explore()),
          },
        },
        child: Focus(autofocus: true, child: child),
      );
}

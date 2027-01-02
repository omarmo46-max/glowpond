import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
import 'api.dart';
import 'models.dart';
import 'theme.dart';

/// Keeps the order but stops one pond from filling the screen: at most one in a row.
List<Post> spreadPonds(List<Post> posts) {
  final rest = [...posts], out = <Post>[];
  while (rest.isNotEmpty) {
    final i = out.isEmpty ? 0 : rest.indexWhere((p) => p.pond != out.last.pond);
    out.add(rest.removeAt(i < 0 ? 0 : i));
  }
  return out;
}

/// Pick ponds you like and join or leave them in one place.
class Interests extends ConsumerWidget {
  const Interests({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Your interests', 'اهتماماتك'))),
      child: SafeArea(child: ListView(children: [
        // Authors from the ponds you joined whom you do not follow yet.
        for (final name in {
          for (final p in s.visible)
            if (s.joined.contains(p.pond) && p.author != s.user && !s.following.contains(p.author)) p.author
        }.take(5))
          CupertinoListTile(
              title: Text(name),
              subtitle: Text(t(context, 'Suggested to follow', 'اقتراح للمتابعة')),
              trailing: CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: online && s.user != null
                      ? () => sync(context, () async {
                            final r = await api('users/$name/follow', {});
                            s.change(() => r['following'] ? s.following.add(name) : s.following.remove(name));
                          })
                      : () => s.change(() => s.following.add(name)),
                  child: Text(t(context, 'Follow', 'متابعة')))),
        for (final pond in s.ponds.keys)
          CupertinoListTile(
              title: Text('p/$pond'),
              trailing: CupertinoSwitch(
                  value: s.joined.contains(pond),
                  onChanged: (on) async {
                    void set(bool v) => s.change(() => v ? s.joined.add(pond) : s.joined.remove(pond));
                    set(on);
                    if (!online || s.user == null) return;
                    var ok = false;
                    await sync(context, () async {
                      await api('ponds/$pond/${on ? 'join' : 'leave'}', {});
                      ok = true;
                    });
                    if (!ok) set(!on);
                  })),
      ])),
    );
  }
}

/// Full screen playback of an already loaded video, with a turn-sideways button.
class FullVideo extends StatefulWidget {
  const FullVideo(this.player, {super.key});
  final VideoPlayerController player;
  @override
  State<FullVideo> createState() => _FullVideoState();
}

class _FullVideoState extends State<FullVideo> {
  var turns = 0;

  @override
  Widget build(BuildContext context) {
    const white = Color(0xFFFFFFFF);
    final p = widget.player;
    return CupertinoPageScaffold(
      backgroundColor: const Color(0xFF000000),
      child: SafeArea(child: Stack(children: [
        Center(
            child: RotatedBox(
                quarterTurns: turns,
                child: AspectRatio(
                    aspectRatio: p.value.aspectRatio,
                    child: GestureDetector(
                        onTap: () => p.value.isPlaying ? p.pause() : p.play(),
                        child: VideoPlayer(p))))),
        CupertinoButton(
            onPressed: () => Navigator.pop(context),
            child: Icon(CupertinoIcons.xmark, color: white, semanticLabel: t(context, 'Close', 'إغلاق'))),
        Align(
            alignment: Alignment.topRight,
            child: CupertinoButton(
                onPressed: () => setState(() => turns = 1 - turns),
                child: Icon(CupertinoIcons.rotate_right, color: white, semanticLabel: t(context, 'Rotate', 'تدوير')))),
      ])),
    );
  }
}

/// Short answers this person reuses. Returns the chosen one.
Future<String?> pickReply(BuildContext context, Store s, String draft) async {
  final text = draft.replaceAll(',', '،').trim();
  return showCupertinoModalPopup<String>(
      context: context,
      builder: (c) => CupertinoActionSheet(
            title: Text(t(c, 'Quick replies', 'ردود جاهزة')),
            message: s.replies.isEmpty
                ? Text(t(c, 'Type a reply, then save it here.', 'اكتب رداً ثم احفظه من هنا.'))
                : null,
            actions: [
              for (final r in s.replies)
                CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, r), child: Text(r, maxLines: 2)),
              if (text.isNotEmpty && !s.replies.contains(text) && s.replies.length < 8)
                CupertinoActionSheetAction(
                    onPressed: () {
                      s.change(() => s.replies.add(text));
                      Navigator.pop(c);
                    },
                    child: Text(t(c, 'Save what I typed', 'حفظ النص المكتوب'))),
              if (s.replies.isNotEmpty)
                CupertinoActionSheetAction(
                    isDestructiveAction: true,
                    onPressed: () {
                      s.change(s.replies.clear);
                      Navigator.pop(c);
                    },
                    child: Text(t(c, 'Delete all', 'حذف الكل'))),
            ],
            cancelButton: CupertinoActionSheetAction(
                onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
          ));
}

import 'package:flutter/cupertino.dart';
import 'more.dart';
import 'package:video_player/video_player.dart';
import 'api.dart';

/// A post's clip. Nothing downloads until the person taps play.
class PostVideo extends StatefulWidget {
  const PostVideo(this.name, {super.key});
  final String name;
  @override
  State<PostVideo> createState() => _PostVideoState();
}

class _PostVideoState extends State<PostVideo> {
  VideoPlayerController? player;
  var failed = false;

  Future<void> toggle() async {
    final p = player;
    if (p != null) {
      if (p.value.isInitialized) p.value.isPlaying ? await p.pause() : await p.play();
      return;
    }
    final made = VideoPlayerController.networkUrl(Uri.parse('$apiUrl/media/${widget.name}'));
    setState(() {
      player = made;
      failed = false;
    });
    try {
      await made.initialize();
      if (!mounted || player != made) return;
      await made.setLooping(true);
      await made.play();
      setState(() {});
    } catch (e) {
      debugPrint('$e');
      await made.dispose();
      if (mounted) {
        setState(() {
          player = null;
          failed = true;
        });
      }
    }
  }

  @override
  void deactivate() {
    player?.pause();
    super.deactivate();
  }

  @override
  void dispose() {
    player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = player;
    final ready = p != null && p.value.isInitialized;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: GestureDetector(
          onTap: toggle,
          child: Container(
            height: 260,
            width: double.infinity,
            color: const Color(0xFF000000),
            child: !ready
                ? Center(
                    child: p != null
                        ? const CupertinoActivityIndicator(color: Color(0xFFFFFFFF))
                        : Icon(failed ? CupertinoIcons.arrow_clockwise : CupertinoIcons.play_circle_fill,
                            size: 56, color: const Color(0xFFFFFFFF), semanticLabel: failed ? 'Retry video' : 'Play video'))
                : ValueListenableBuilder(
                    valueListenable: p,
                    builder: (_, value, __) => Stack(alignment: Alignment.center, children: [
                      AspectRatio(aspectRatio: value.aspectRatio, child: VideoPlayer(p)),
                      if (!value.isPlaying)
                        const Icon(CupertinoIcons.play_circle_fill, size: 56, color: Color(0xFFFFFFFF)),
                      Positioned(
                          right: 0,
                          top: 0,
                          child: CupertinoButton(
                              onPressed: () => Navigator.of(context, rootNavigator: true)
                                  .push(CupertinoPageRoute<void>(builder: (_) => FullVideo(p))),
                              child: const Icon(CupertinoIcons.fullscreen,
                                  color: Color(0xFFFFFFFF), semanticLabel: 'Full screen'))),
                      Positioned(left: 0, right: 0, bottom: 0, child: VideoProgressIndicator(p, allowScrubbing: true)),
                    ])),
          ),
        ),
      ),
    );
  }
}

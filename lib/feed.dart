import 'capsules.dart';
import 'daily.dart';
import 'shell_ui.dart';
import 'search_page.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'video.dart';
import 'dart:math';
import 'ponds.dart' show ask;
import 'package:flutter/cupertino.dart';
import 'share.dart';
import 'ads.dart';
import 'ranking.dart';
import 'me_hub.dart';
import 'smart.dart';
import 'more.dart';
import 'browse.dart';
import 'community.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'account.dart';
import 'api.dart';
import 'blocked.dart';
import 'comment_extras.dart';
import 'bloop.dart';
import 'decorate.dart';
import 'draft.dart';
import 'edit.dart';
import 'stickers.dart';
import 'style.dart';
import 'suggested.dart';
import 'effects.dart';
import 'extras.dart';
import 'game.dart';
import 'me.dart';
import 'meme.dart';
import 'photo_edit.dart';
import 'links.dart';
import 'models.dart';
import 'motion.dart';
import 'profile.dart';
import 'progress.dart';
import 'scenes.dart';
import 'social.dart';
import 'gift_fx.dart';
import 'gift_on.dart';
import 'sheet.dart';
import 'sounds.dart';
import 'theme.dart';

void _open(BuildContext c, Widget page) =>
    Navigator.of(c, rootNavigator: true).push(CupertinoPageRoute(builder: (_) => page));

/// Runs [call] after the screen already changed, and puts it back if the server says no.
Future<void> _orUndo(BuildContext context, Store s, VoidCallback undo, Future<void> Function() call) async {
  var ok = !online;
  await sync(context, () async {
    await call();
    ok = true;
  });
  if (!ok) s.change(undo);
}

String postType(Post p) => p.video != null
    ? 'video'
    : p.poll.isNotEmpty
        ? 'poll'
        : p.image != null || p.images.isNotEmpty
            ? 'photo'
            : p.link != null
                ? 'link'
                : 'text';

/// Minutes to read a long text at 200 words a minute; 0 for a short one.
int readMinutes(String text) {
  final words = RegExp(r'\S+').allMatches(text).length;
  return words < 150 ? 0 : (words / 200).ceil();
}

/// New notices since the inbox was last opened.
final unseenNotices = FutureProvider.autoDispose<int>((ref) async {
  // Signing in or out asks again.
  if (!online || ref.watch(storeProvider.select((s) => s.user)) == null) return 0;
  return (await api('me/notices/count') as Map)['count'] as int;
});

class Feed extends ConsumerStatefulWidget {
  const Feed({super.key});
  @override
  ConsumerState<Feed> createState() => _FeedState();
}

class _FeedState extends ConsumerState<Feed> {
  bool following = false;
  final top = ScrollController();

  void toTop() {
    if (!top.hasClients) return;
    if (still(context)) {
      top.jumpTo(0);
    } else {
      top.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    }
  }

  @override
  void initState() {
    super.initState();
    homeTop.addListener(toTop);
  }

  @override
  void dispose() {
    homeTop.removeListener(toTop);
    top.dispose();
    super.dispose();
  }

  Widget bell(BuildContext context) {
    final signed = online && ref.watch(storeProvider).user != null;
    final count = signed ? ref.watch(unseenNotices).valueOrNull ?? 0 : 0;
    return CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: () async {
          await Navigator.of(context, rootNavigator: true)
              .push(CupertinoPageRoute<void>(builder: (_) => signed ? const Inbox() : const Alerts()));
          if (mounted) ref.invalidate(unseenNotices);
        },
        child: Stack(clipBehavior: Clip.none, children: [
          Icon(CupertinoIcons.bell, semanticLabel: t(context, 'Notifications', 'الإشعارات')),
          if (count > 0) PositionedDirectional(top: -6, end: -8, child: CountBadge(count)),
        ]));
  }

  Widget actions(BuildContext context, Store s) => Row(mainAxisSize: MainAxisSize.min, children: [
        CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => newPost(context, s),
            child: Icon(CupertinoIcons.plus_circle_fill, size: 24, semanticLabel: t(context, 'New post', 'منشور جديد'))),
        const SizedBox(width: 8),
        CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () => _open(context, const MePage()),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Avatar(s.avatar, size: 28, photo: s.photo, name: s.user),
              Text(t(context, 'You', 'أنت'), textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 11, height: 1.2, fontWeight: FontWeight.w700)),
            ])),
      ]);

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    // One mixed feed: recent and well liked first, with followed people and ponds lifted.
    double score(Post p) => feedScore(
        weight: p.weight, age: p.age, person: s.following.contains(p.author), pond: p.pond != profilePond && s.joined.contains(p.pond));
    final posts = s.visible
        .where(s.showInFeed)
        .where((p) => !following || s.joined.contains(p.pond) || s.following.contains(p.author))
        .toList()
      ..sort((a, b) => score(b).compareTo(score(a)));
    if (s.flags.contains('mixTypes')) {
      final mixed = spreadTypes<Post>(posts, postType);
      posts
        ..clear()
        ..addAll(mixed);
    }
    if (s.flags.contains('variety')) {
      final spread = spreadPonds(posts);
      posts
        ..clear()
        ..addAll(spread);
    }
    return CupertinoPageScaffold(
      child: CustomScrollView(
          key: const PageStorageKey('home-feed'),
          controller: top,
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
        // Top bar: notifications, search capsule, new post and profile.
        SliverToBoxAdapter(
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: Row(children: [
                bell(context),
                const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: () => _open(context, const Search()),
                    child: Container(
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(21), border: Border.all(color: CupertinoColors.systemGrey.withOpacity(.4))),
                      child: Text(t(context, 'Search Glowpond', 'ابحث في Glowpond'), style: const TextStyle(color: CupertinoColors.systemGrey)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                actions(context, s),
              ]),
            ),
          ),
        ),
        // Bloop dives deeper the further you pull.
        CupertinoSliverRefreshControl(
          refreshTriggerPullDistance: 110,
          refreshIndicatorExtent: 70,
          onRefresh: () async {
            Haptics.mediumImpact();
            ref.invalidate(suggestedPonds);
            ref.invalidate(unseenNotices);
            if (online) await reload(s, keep: true);
          },
          builder: (_, mode, pulled, trigger, extent) => ClipRect(
            child: OverflowBox(
              maxHeight: double.infinity,
              alignment: Alignment.bottomCenter,
              child: Transform.rotate(
                angle: (pulled / trigger).clamp(0.0, 1.0) * .35,
                child: Bloop(
                    size: (pulled * .55).clamp(0.0, 60.0),
                    mood: mode == RefreshIndicatorMode.drag ? Mood.happy : Mood.surprised),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
          sliver: SliverList.list(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final (value, label) in [(false, t(context, 'Discover', 'اكتشف')), (true, t(context, 'Following', 'المتابَعة'))])
                CupertinoButton(
                  onPressed: () => setState(() => following = value),
                  child: Container(
                    padding: const EdgeInsets.only(bottom: 4),
                    decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(width: 2, color: following == value ? CupertinoTheme.of(context).primaryColor : const Color(0x00000000)))),
                    child: Text(label,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: following == value ? CupertinoTheme.of(context).textTheme.textStyle.color : CupertinoColors.systemGrey)),
                  ),
                ),
            ]),
            if (online && !following)
              CupertinoListTile(
                  leading: const Icon(CupertinoIcons.sun_max_fill, color: yellow),
                  title: Text(t(context, 'Topic of the day', 'موضوع اليوم')),
                  subtitle: Text(dailyTopic(context, DateTime.now().millisecondsSinceEpoch ~/ 86400000)),
                  trailing: const CupertinoListTileChevron(),
                  onTap: () => _open(context, DailyPage(s.user))),
            if (online && !following)
              CupertinoListTile(
                  leading: const Icon(CupertinoIcons.hourglass, color: violet),
                  title: Text(t(context, 'Time capsules', 'الكبسولات الزمنية')),
                  trailing: const CupertinoListTileChevron(),
                  onTap: () => _open(context, CapsulesPage(s.user))),
            if (s.loading) const Padding(padding: EdgeInsets.all(24), child: SlowLoader()),
            if (!s.loading && (s.failed || posts.isEmpty))
              Padding(padding: const EdgeInsets.all(32), child: Column(children: [
                if (s.failed) BloopScene(s.offline ? Scene.frozen : Scene.pipe) else const Bloop(mood: Mood.sleepy),
                Text(
                    s.failed
                        ? t(context, "Couldn't reach the pond.", 'تعذر الوصول إلى البركة.')
                        : following
                            ? t(context, 'Follow people or join ponds to fill this page.', 'تابع أشخاصاً أو انضم إلى برك لتمتلئ هذه الصفحة.')
                            : t(context, 'Nothing here yet. Be the first splash.', 'لا شيء هنا بعد. كن أول من يصنع موجة.'),
                    textAlign: TextAlign.center),
                if (s.failed)
                  CupertinoButton(
                      onPressed: () {
                        s.change(() => s.loading = true);
                        reload(s);
                      },
                      child: Text(t(context, 'Try again', 'حاول مرة أخرى'))),
              ])),
            if (!s.loading && !s.failed && posts.isEmpty) const SuggestedPonds(key: ValueKey('suggested-ponds')),
            for (final (i, p) in posts.indexed) ...[
              if (i == 4) const AdSlot('feed', key: ValueKey('feed-ad')),
              Appear(p, key: ValueKey<Object>(p.id ?? p), child: Press(child: PostCard(p))),
              // After the second post, or after the only one.
              if (!following && i == (posts.length > 1 ? 1 : 0)) const SuggestedPonds(key: ValueKey('suggested-ponds')),
            ],
            if (s.cursor != null)
              CupertinoButton(
                  onPressed: s.loadingMore ? null : () => sync(context, () => loadMore(s)),
                  child: s.loadingMore
                      ? const CupertinoActivityIndicator()
                      : Text(t(context, 'Load older posts', 'تحميل منشورات أقدم'))),
          ]),
        ),
      ]),
    );
  }
}

class PostCard extends ConsumerWidget {
  const PostCard(this.post, {super.key, this.full = false});
  final Post post;
  final bool full;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(storeProvider);
    Widget button(IconData i, String label, VoidCallback f, [Color? color]) => CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(32, 32),
        onPressed: () {
          Haptics.selectionClick();
          play(ref, label == 'Free award' ? 'award' : s.tapSound);
          f();
        },
        // The chosen action pops with a small spring.
        child: AnimatedScale(
            scale: color == null ? 1 : 1.22,
            duration: Duration(milliseconds: still(context) ? 0 : 450),
            curve: Curves.elasticOut,
            child: Icon(i, size: 18, semanticLabel: label, color: color ?? CupertinoTheme.of(context).textTheme.textStyle.color)));
    // Outlined capsule around a group of actions.
    final line = CupertinoColors.systemGrey.withOpacity(.3);
    Widget pill(List<Widget> items) => Container(
        margin: const EdgeInsetsDirectional.only(end: 8),
        constraints: const BoxConstraints(minWidth: 38),
        decoration: BoxDecoration(border: Border.all(color: line), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: items));
    return Padding(
      padding: EdgeInsets.only(top: ref.watch(compactProvider) ? 2 : 6),
      // The card swells once when it receives an award.
      child: Swell(
        value: post.awards,
        child: GestureDetector(
        onTap: full ? null : () => _open(context, PostPage(post)),
        onLongPress: () {
          Haptics.mediumImpact();
          postMenu(context, s, post, full: full, ref: ref);
        },
        child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: line))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          postBadge(post),
          Row(children: [
            Framed(post.author == s.user ? s.frame : post.frame,
                child: Avatar(post.author == s.user ? s.avatar : post.avatar,
                    size: 28, photo: post.author == s.user ? s.photo : post.photo, name: post.author)),
            const SizedBox(width: 8),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                    child: GestureDetector(
                        onTap: () => _open(context, UserPage(post.author)),
                        child: NameTag(post.author, post.author == s.user ? s.nameFx : post.nameFx))),
                if (post.coauthor != null)
                  Flexible(
                      child: GestureDetector(
                          onTap: () => _open(context, UserPage(post.coauthor!)),
                          child: Text(' + ${post.coauthor}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)))),
              ]),
              Text(['\u2068${pondLabel(context, post.pond)}\u2069', '\u2068${post.age < 24 ? t(context, '${post.age}h', '${post.age} س') : t(context, '${post.age ~/ 24}d', '${post.age ~/ 24} ي')}\u2069', if (post.userFlair != null) post.userFlair!].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: CupertinoColors.systemGrey)),
            ])),
            if (s.user != null && s.user != post.author && !s.following.contains(post.author))
              CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  onPressed: () {
                    s.change(() => s.following.add(post.author));
                    _orUndo(context, s, () => s.following.remove(post.author), () async {
                      // The server toggles, so its answer is what counts.
                      final r = await api('users/${post.author}/follow', {});
                      s.change(() => r['following'] == true ? s.following.add(post.author) : s.following.remove(post.author));
                    });
                  },
                  child: Text(t(context, 'Follow', 'متابعة'))),
            button(CupertinoIcons.ellipsis, 'More', () => postMenu(context, s, post, full: full, ref: ref)),
          ]),
          const SizedBox(height: 10),
          if (post.ai)
            Text(t(context, 'Made with AI', 'صُنع بالذكاء الاصطناعي'), style: const TextStyle(color: violet, fontSize: 13)),
          if (post.removed != null && full) const Center(child: BloopScene(Scene.lost)),
          if (post.removed != null)
            Text('${t(context, 'Removed. Reason:', 'أزيل. السبب:')} ${post.removed}'),
          if (post.flair != null)
            Text('# ${post.flair}', style: const TextStyle(color: yellow, fontWeight: FontWeight.w700)),
          if (post.series.isNotEmpty)
            CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => _open(context, SeriesPage(post.author, post.series)),
                child: Text('📚 ${post.series}')),
          if (!full && post.best != null)
            Text('★ ${t(context, 'Has a chosen reply', 'فيه زبدة')}',
                style: const TextStyle(color: yellow, fontSize: 12, fontWeight: FontWeight.w800)),
          DefaultTextStyle.merge(
              maxLines: full ? null : 4,
              overflow: full ? null : TextOverflow.ellipsis,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: s.flags.contains('reading') ? 1.8 : 1.4),
              child: FxText(post.text, post.fx)),
          if (!full && readMinutes(post.text) > 0)
            Text(t(context, '${readMinutes(post.text)} min read', 'قراءة ${readMinutes(post.text)} د'),
                style: const TextStyle(fontSize: 12, color: CupertinoColors.systemGrey)),
          if (post.outcome != null)
            full
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text('${t(context, 'What happened', 'ماذا حدث بعد ذلك')}: ${post.outcome}',
                        style: const TextStyle(color: teal, fontWeight: FontWeight.w700)))
                : Text('↻ ${t(context, 'Has an update', 'فيه تحديث')}',
                    style: const TextStyle(color: teal, fontSize: 12, fontWeight: FontWeight.w800)),
          if (hasShortLink(post.text)) const LinkWarning(),
          if (post.edited)
            Text(t(context, 'edited', 'مُعدّل'), style: const TextStyle(fontSize: 12, color: CupertinoColors.systemGrey)),
          if (post.image != null) Padding(padding: const EdgeInsets.only(top: 8), child: ClipRRect(borderRadius: BorderRadius.circular(18), child: PostImage(post.image!, alt: post.altAt(0)))),
          if (post.video != null) PostVideo(post.video!, key: ValueKey(post.video)),
          if (post.sticker != null) Sticker(post.sticker!),
          if (post.shared) SharedPost(post.original),
          Extras(post, s),
          const SizedBox(height: 8),
          // The actions shrink together when counts or extra buttons do not fit.
          Row(children: [
            Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Row(mainAxisSize: MainAxisSize.min, children: [
            pill([
            button(CupertinoIcons.arrow_up, 'Ripple Up',
                () {
              if (online && s.user == null) {
                _open(context, const SignUp());
                return;
              }
              final before = post.vote;
              s.change(() => post.vote = before == 1 ? 0 : 1);
              _orUndo(context, s, () => post.vote = before, () => api('posts/${post.id}/vote', {'value': post.vote}));
            }, post.vote == 1 ? yellow : null),
            Ripple(post.vote, child: AnimatedSwitcher(
                duration: Duration(milliseconds: still(context) ? 0 : 250),
                transitionBuilder: (child, a) => FadeTransition(opacity: a, child: SlideTransition(
                    position: Tween(begin: const Offset(0, .6), end: Offset.zero).animate(a), child: child)),
                child: Text(post.scoreHidden ? '•' : '${post.total}', key: ValueKey(post.total), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)))),
            Container(width: 1, height: 18, margin: const EdgeInsetsDirectional.only(start: 8), color: line),
            button(CupertinoIcons.arrow_down, 'Ripple Down',
                () {
              if (online && s.user == null) {
                _open(context, const SignUp());
                return;
              }
              final before = post.vote;
              s.change(() => post.vote = before == -1 ? 0 : -1);
              _orUndo(context, s, () => post.vote = before, () => api('posts/${post.id}/vote', {'value': post.vote}));
            }, post.vote == -1 ? violet : null),
            ]),
            pill([CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(32, 32),
              onPressed: full ? null : () => _open(context, PostPage(post)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(CupertinoIcons.chat_bubble, size: 18, semanticLabel: t(context, 'Comments', 'التعليقات'), color: CupertinoTheme.of(context).textTheme.textStyle.color),
                const SizedBox(width: 6),
                // Offline posts have no server count, so use what is loaded.
                Text('${post.commentCount > post.comments.length ? post.commentCount : post.comments.length}',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: CupertinoTheme.of(context).textTheme.textStyle.color)),
              ]),
            )]),
            pill([
            button(CupertinoIcons.gift, 'Free award', () {
              if (post.awarded || s.user == post.author) return;
              if (online && s.user == null) {
                _open(context, const SignUp());
                return;
              }
              fireflies(context);
              giftBurst(context, 'lotus');
              toast(context, t(context, 'Fireflies sent ✨', 'اليراعات وصلت ✨'));
              final note = 'Firefly award sent to ${post.author}';
              s.change(() {
                post.awarded = true;
                post.awards++;
                s.notes.insert(0, note);
              });
              _orUndo(context, s, () {
                post.awarded = false;
                post.awards--;
                s.notes.remove(note);
              }, () => api('posts/${post.id}/award', {}));
            }, post.awarded ? yellow : null),
            if (post.awards > 0) Image.asset('assets/art/award_lotus.webp', width: 22, height: 22, semanticLabel: 'Awards'),
            if (post.awards > 0) Padding(padding: const EdgeInsetsDirectional.only(start: 4, end: 10), child: Text('${post.awards}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
            ]),
            if (online && post.id != null && post.removed == null && post.pond != profilePond)
              pill([button(CupertinoIcons.repeat, t(context, 'Repost', 'إعادة نشر'), () {
                if (s.user == null) {
                  _open(context, const SignUp());
                  return;
                }
                repost(context, s, post);
              })]),
            ]))),
            if (post.removed == null)
              pill([button(CupertinoIcons.arrowshape_turn_up_right, t(context, 'Share', 'مشاركة'), () => showShare(context, s, post))]),
            pill([button(post.saved ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark, 'Save',
                () {
              if (online && s.user == null) {
                _open(context, const SignUp());
                return;
              }
              final before = post.saved;
              s.change(() => post.saved = !before);
              toast(context, post.saved ? t(context, 'Saved ✓', 'تم الحفظ ✓') : t(context, 'Removed from saved', 'أزيل من المحفوظات'));
              _orUndo(context, s, () => post.saved = before, () => api('posts/${post.id}/save', {'saved': !before}));
            })]),
          ]),
        ])),
      ),
      ),
    );
  }
}

class PostPage extends ConsumerStatefulWidget {
  const PostPage(this.post, {super.key});
  final Post post;
  @override
  ConsumerState<PostPage> createState() => _PostPageState();
}

class _PostPageState extends ConsumerState<PostPage> {
  final input = TextEditingController();
  static const _vault = FlutterSecureStorage();
  String? get draftKey => widget.post.id == null ? null : 'cdraft_${widget.post.id}';

  Future<void> restoreDraft() async {
    final key = draftKey;
    try {
      final saved = key == null ? null : await _vault.read(key: key);
      if (!mounted) return;
      if (saved != null && input.text.isEmpty) input.text = saved;
      // Saved as the person types; an empty box removes the draft.
      input.addListener(() async {
        if (key == null) return;
        try {
          await _vault.write(key: key, value: input.text.isEmpty ? null : input.text);
        } catch (e) {
          debugPrint('$e');
        }
      });
    } catch (e) {
      debugPrint('$e');
    }
  }
  Comment? replyTo;
  final folded = <Comment>{};
  var query = '';
  final scroll = ScrollController();
  final topKeys = <Comment, GlobalKey>{};

  /// When this person last opened the post; null on the first visit.
  DateTime? lastVisit;

  Future<void> markVisit() async {
    final user = ref.read(storeProvider).user, id = widget.post.id;
    if (user == null || id == null) return;
    final key = 'visit_${user}_$id';
    try {
      final before = DateTime.tryParse(await _vault.read(key: key) ?? '');
      await _vault.write(key: key, value: DateTime.now().toIso8601String());
      if (mounted) setState(() => lastVisit = before);
    } catch (e) {
      debugPrint('$e');
    }
  }

  bool isNew(Comment c) =>
      !c.deleted && lastVisit != null && c.at.isAfter(lastVisit!) && c.author != ref.read(storeProvider).user;

  int newCount(List<Comment> list) => list.fold(0, (n, c) => n + (isNew(c) ? 1 : 0) + newCount(c.replies));

  /// Scrolls to the next top-level comment below the current position.
  void nextComment() {
    final offsets = <double>[];
    for (final key in topKeys.values) {
      final box = key.currentContext?.findRenderObject();
      if (box == null || !box.attached) continue;
      offsets.add(RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset);
    }
    offsets.sort();
    final max = scroll.position.maxScrollExtent;
    for (final o in offsets) {
      final target = o.clamp(0.0, max);
      if (target > scroll.offset + 4) {
        scroll.animateTo(target, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
        return;
      }
    }
  }
  var order = 0; // 0 top, 1 new, 2 old, 3 most discussed, 4 questions, 5 controversial

  List<(String, IconData, String)> orders(BuildContext c) => [
        ('0', CupertinoIcons.rocket, t(c, 'Top', 'الأعلى')),
        ('1', CupertinoIcons.clock, t(c, 'New', 'الأحدث')),
        ('4', CupertinoIcons.mic, t(c, 'Q&A', 'أسئلة وأجوبة')),
        ('5', CupertinoIcons.arrow_up_arrow_down, t(c, 'Controversial', 'مثير للجدل')),
        ('3', CupertinoIcons.chat_bubble_2, t(c, 'Most discussed', 'الأكثر نقاشاً')),
        ('2', CupertinoIcons.time, t(c, 'Old', 'الأقدم')),
      ];

  Future<void> pickOrder() async {
    final pick = await pickSheet(context, t(context, 'Sort comments by', 'فرز التعليقات حسب'), orders(context), selected: '$order');
    if (pick != null && mounted) setState(() => order = int.parse(pick));
  }
  var spans = <Span>[];
  var old = '';
  var busy = false;

  void typed(String now) => setState(() {
        spans = shiftSpans(old, now, spans);
        old = now;
      });

  Future<void> pickEffect() async {
    // Read the selection before the sheet takes focus.
    final r = input.selection;
    final fx = !r.isValid || r.isCollapsed
        ? null
        : await showCupertinoModalPopup<Fx>(
            context: context,
            builder: (c) => CupertinoActionSheet(
                  actions: [
                    for (final f in Fx.values)
                      CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, f), child: Text(fxName(c, f)))
                  ],
                  cancelButton: CupertinoActionSheetAction(
                      onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
                ));
    if (fx == null || !mounted) return;
    final next = addSpan(spans, input.text, r.start, r.end, fx, 2);
    if (next != null) setState(() => spans = next);
  }

  Future<void> submit() async {
    final s = ref.read(storeProvider);
    final text = input.text;
    if (busy || text.trim().isEmpty) return;
    if (s.user == null) {
      _open(context, const SignUp());
      return;
    }
    // A breath before a heated reply; the person still decides.
    if (soundsHeated(text)) {
      busy = true;
      final send = await sure(context, t(context, 'Send it like this?', 'ترسله كده؟'), t(context, 'Send', 'إرسال'),
          t(context, 'It reads as shouting. You can cancel and soften it.', 'شكله فيه عصبية. تقدر تلغي وتهدّيه.'));
      busy = false;
      if (!send || !mounted) return;
    }
    if (online) {
      busy = true;
      final ok = await send(text, null, spans);
      busy = false;
      if (!ok || !mounted) return; // Keep the text so nothing is lost.
    } else {
      s.change(() => (replyTo?.replies ?? widget.post.comments).add(Comment(s.user!, text, spans)));
    }
    Haptics.lightImpact();
    setState(() {
      replyTo = null;
      // Anything typed while it was being sent stays in the box.
      if (input.text != text) return;
      spans = [];
      old = '';
      input.clear();
    });
  }

  Future<void> rate(Comment c, int value) async {
    final s = ref.read(storeProvider);
    if (online && (s.user == null || c.id == null)) {
      if (s.user == null) _open(context, const SignUp());
      return;
    }
    final before = c.vote;
    Haptics.selectionClick();
    s.change(() => c.vote = before == value ? 0 : value);
    if (!online) return;
    var ok = false;
    await sync(context, () async {
      await api('comments/${c.id}/vote', {'value': c.vote});
      ok = true;
    });
    if (!ok) s.change(() => c.vote = before);
  }

  Widget arrow(Comment c, int value, IconData icon, String label, Color color) => CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      onPressed: () => rate(c, value),
      child: Icon(icon, size: 18, semanticLabel: label, color: c.vote == value ? color : null));

  @override
  void initState() {
    super.initState();
    markVisit();
    restoreDraft();
    final id = widget.post.id;
    if (id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final s = ref.read(storeProvider);
        s.change(() {
          s.read.add(id);
          if (s.read.length > 500) s.read.remove(s.read.first);
        });
      });
    }
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => sync(context, () => loadComments(ref.read(storeProvider), widget.post)));
  }

  Future<bool> send(String text, String? sticker, [List<Span> fx = const [], String? video, String? image]) async {
    var ok = false;
    await sync(context, () async {
      final s = ref.read(storeProvider);
      await api('posts/${widget.post.id}/comments',
          {'text': text, 'sticker': sticker, 'video': video, 'image': image, 'parentId': replyTo?.id, 'effects': spansJson(fx)});
      ok = true;
      // A sticker or media reply ends the reply too, not only text.
      if (mounted) setState(() => replyTo = null);
      await loadComments(s, widget.post);
    });
    return ok;
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> edit(Comment c) async {
    final s = ref.read(storeProvider);
    await Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(
        builder: (_) => EditText(c.text, c.fx, save: (text, fx) async {
              if (fx.length > 2) return false;
              var ok = !online;
              await sync(context, () async {
                await api('comments/${c.id}/edit', {'text': text, 'effects': spansJson(fx)});
                ok = true;
              });
              if (ok) {
                s.change(() {
                  c.text = text;
                  c.fx = fx;
                  c.edited = true;
                });
              }
              return ok;
            })));
    if (mounted) setState(() {});
  }

  Comment? findComment(List<Comment> list, String id) {
    for (final c in list) {
      if (c.id == id) return c;
      final inside = findComment(c.replies, id);
      if (inside != null) return inside;
    }
    return null;
  }

  void jumpTo(Comment c) {
    final target = topKeys[c]?.currentContext;
    if (target != null) Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 300));
  }

  /// The chosen reply on top, then shortcuts to the strongest and the most argued one.
  List<Widget> highlights() {
    final post = widget.post, all = post.comments.where((c) => !c.deleted && !ref.read(storeProvider).blocked.contains(c.author)).toList();
    final best = post.best == null ? null : findComment(post.comments, post.best!);
    double argued(Comment c) => c.replies.length / (c.total.abs() + 1);
    return [
      if (best != null && !best.deleted && !ref.read(storeProvider).blocked.contains(best.author))
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: yellow.withValues(alpha: .14), borderRadius: BorderRadius.circular(16), border: Border.all(color: yellow)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('★ ${t(context, 'Chosen reply', 'الزبدة')} · ${best.author}', style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(best.text, maxLines: 4, overflow: TextOverflow.ellipsis),
          ]),
        ),
      if (!contest && all.length >= 4)
        Wrap(spacing: 8, children: [
          CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => jumpTo(all.reduce((a, b) => b.total > a.total ? b : a)),
              child: Text(t(context, 'Strongest reply', 'أقوى رد'))),
          if (all.any((c) => c.replies.length >= 2))
            CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: () => jumpTo(all.reduce((a, b) => argued(b) > argued(a) ? b : a)),
                child: Text(t(context, 'Most argued', 'أكثر رد عليه نقاش'))),
        ]),
    ];
  }

  Future<void> menu(Comment c) async {
    final s = ref.read(storeProvider);
    final own = s.user != null && c.author == s.user;
    Haptics.mediumImpact();
    final mine = own && (c.id != null || !online), other = !own && s.user != null && c.id != null;
    // Same sheet as the post menu: everyday actions first, the red ones last.
    final pick = await pickSheet(context, c.author, [
      if (online && s.user != null && widget.post.author == s.user && c.id != null && widget.post.id != null)
        ('best', widget.post.best == c.id ? CupertinoIcons.star_slash : CupertinoIcons.star,
            widget.post.best == c.id ? t(context, 'Remove chosen reply', 'إلغاء الزبدة') : t(context, 'Choose as best reply', 'اختاره زبدة الردود')),
      ('reply', CupertinoIcons.reply, t(context, 'Reply', 'رد')),
      ('quote', CupertinoIcons.text_quote, t(context, 'Quote', 'اقتباس')),
      ('copy', CupertinoIcons.doc_on_doc, t(context, 'Copy text', 'نسخ النص')),
      if (other && online) ('gift', CupertinoIcons.gift, t(context, 'Send a gift', 'إرسال هدية')),
      if (mine) ('edit', CupertinoIcons.pencil, t(context, 'Edit comment', 'تعديل التعليق')),
      if (other) ('report', CupertinoIcons.flag, t(context, 'Report comment', 'الإبلاغ عن التعليق')),
      if (own) ('delete', CupertinoIcons.trash, t(context, 'Delete comment', 'حذف التعليق')),
    ], danger: const {'report', 'delete'});
    if (!mounted || pick == null) return;
    if (pick == 'copy') {
      await Clipboard.setData(ClipboardData(text: c.text));
      return;
    }
    if (pick == 'quote') {
      final line = c.text.replaceAll('\n', ' ').characters;
      final quote = '«${line.take(80)}${line.length > 80 ? '…' : ''}» ';
      setState(() => replyTo = c);
      input.text = '$quote${input.text}';
      typed(input.text);
      return;
    }
    if (pick == 'reply') setState(() => replyTo = c);
    if (pick == 'best') {
      final next = widget.post.best == c.id ? null : c.id;
      await sync(context, () async {
        await api('posts/${widget.post.id}/best', {'commentId': next});
        s.change(() => widget.post.best = next);
      });
      return;
    }
    if (pick == 'gift' && widget.post.id != null) {
      await giveGift(context, ref, kind: 'comment', id: c.id!, postId: widget.post.id!);
      return;
    }
    if (pick == 'edit') await edit(c);
    if (pick == 'report') {
      await sync(context, () async {
        await api('comments/${c.id}/report', {'reason': 'abuse'});
        if (mounted) toast(context, t(context, 'Report sent', 'تم إرسال البلاغ'));
      });
    }
    if (pick == 'delete' &&
        mounted &&
        await sure(context, t(context, 'Delete this comment?', 'هل تريد حذف التعليق؟'), t(context, 'Delete', 'حذف')) && mounted) {
      if (!online) {
        s.change(() => c.deleted = true);
      } else if (c.id != null) {
        await sync(context, () async {
          await api('comments/${c.id}/delete', {});
          await loadComments(s, widget.post);
        });
        if (mounted) setState(() => replyTo = null);
      }
    }
  }

  final seed = Random().nextInt(1 << 30);
  bool get contest => widget.post.commentMode == 'contest';
  bool answered(Comment c) => c.replies.any((r) => r.author == widget.post.author && !r.deleted);

  Future<void> pickMode() async {
    final pick = await showCupertinoModalPopup<String>(
        context: context,
        builder: (m) => CupertinoActionSheet(
              title: Text(t(m, 'Comment mode', 'وضع التعليقات')),
              message: Text(t(m, 'Contest: random order and hidden scores. Q&A: questions you answered come first.',
                  'المسابقة: ترتيب عشوائي ونقاط مخفية. سؤال وجواب: الأسئلة المُجابة أولاً.')),
              actions: [
                for (final e in {
                  'normal': t(m, 'Normal', 'عادي'),
                  'qa': t(m, 'Q&A', 'سؤال وجواب'),
                  'contest': t(m, 'Contest', 'مسابقة'),
                }.entries)
                  CupertinoActionSheetAction(onPressed: () => Navigator.pop(m, e.key), child: Text(e.value)),
              ],
              cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(m), child: Text(t(m, 'Cancel', 'إلغاء'))),
            ));
    if (pick == null || !mounted) return;
    final s = ref.read(storeProvider);
    final mode = pick == 'normal' ? null : pick;
    if (online && widget.post.id != null) {
      await sync(context, () async {
        await api('posts/${widget.post.id}/mode', {'mode': mode});
        s.change(() => widget.post.commentMode = mode);
        await loadComments(s, widget.post);
      });
    } else {
      s.change(() => widget.post.commentMode = mode);
    }
    if (mounted) setState(() {});
  }

  List<Comment> sorted(List<Comment> list) => [...list]..sort((a, b) {
        if (contest) return Object.hash(seed, a.id ?? a.text).compareTo(Object.hash(seed, b.id ?? b.text));
        if (widget.post.commentMode == 'qa' && answered(a) != answered(b)) return answered(a) ? -1 : 1;
        return switch (order) {
        0 => b.total != a.total ? b.total - a.total : a.at.compareTo(b.at),
        1 => b.at.compareTo(a.at),
        3 => b.replies.length != a.replies.length ? b.replies.length - a.replies.length : b.total - a.total,
        4 => answered(a) != answered(b) ? (answered(a) ? -1 : 1) : b.total - a.total,
        // Many replies for a score near zero means people disagree.
        5 => (b.replies.length / (b.total.abs() + 1)).compareTo(a.replies.length / (a.total.abs() + 1)),
        _ => a.at.compareTo(b.at),
        };
      });

  bool own(Comment c) => c.author == ref.read(storeProvider).user;

  List<Widget> tree(List<Comment> list, int depth) => [
        for (final c in sorted(list).where((c) => !ref.read(storeProvider).blocked.contains(c.author) && !ref.read(storeProvider).isMuted(c.text) && commentMatches(c, query))) ...[
          Padding(
            key: depth == 0 ? topKeys.putIfAbsent(c, GlobalKey.new) : null,
            padding: EdgeInsetsDirectional.only(start: min(depth, 4) * 18, top: 12),
            child: GestureDetector(
              onTap: () => setState(() => folded.contains(c) ? folded.remove(c) : folded.add(c)),
              onLongPress: c.deleted ? null : () => menu(c),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Builder(builder: (_) {
                  final s = ref.read(storeProvider);
                  final own = c.author == s.user;
                  return Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                    if (!ref.read(readingProvider)) ...[
                      Framed(own ? s.frame : c.frame,
                          child: Avatar(own ? s.avatar : c.avatar, size: 24, photo: own ? s.photo : c.photo, name: c.author)),
                      const SizedBox(width: 6),
                    ],
                    NameTag(c.author, own ? s.nameFx : c.nameFx),
                    Text(' · ${shortAge(c.at, DateTime.now(), arabic: t(context, 'en', 'ar') == 'ar')}',
                        style: const TextStyle(fontSize: 12, color: CupertinoColors.systemGrey)),
                    if (isNew(c))
                      Text('  ${t(context, 'NEW', 'جديد')}',
                          style: const TextStyle(color: pink, fontSize: 12, fontWeight: FontWeight.w800)),
                    if (c.isMod && !c.deleted)
                      Text('  ${t(context, 'MOD', 'مشرف')}',
                          style: const TextStyle(color: teal, fontSize: 12, fontWeight: FontWeight.w700)),
                    if (c.userFlair != null) Text('  ${c.userFlair}', style: const TextStyle(color: teal, fontSize: 13)),
                  ]);
                }),
                if ((widget.post.flair == 'AMA' && c.author == widget.post.author) || folded.contains(c))
                  Text('${widget.post.flair == 'AMA' && c.author == widget.post.author ? 'AMA host' : ''}${folded.contains(c) ? '  [+]' : ''}', style: const TextStyle(color: violet)),
                if (c.author == widget.post.author && widget.post.flair != 'AMA')
                  Text(t(context, 'Post author', 'صاحب المنشور'),
                      style: const TextStyle(color: yellow, fontSize: 12, fontWeight: FontWeight.w700)),
                if (widget.post.commentMode == 'qa' && depth == 0 && answered(c))
                  Text(t(context, '✓ Answered', '✓ تمت الإجابة'),
                      style: const TextStyle(color: teal, fontSize: 12, fontWeight: FontWeight.w700)),
                if (!folded.contains(c) && !c.deleted && hasShortLink(c.text)) const LinkWarning(),
                if (!folded.contains(c))
                  c.deleted ? Text(t(context, '[deleted]', '[محذوف]')) : FxText(c.text, c.fx),
                if (!folded.contains(c) && !c.deleted && c.edited)
                  Text(t(context, 'edited', 'مُعدّل'), style: const TextStyle(fontSize: 12, color: CupertinoColors.systemGrey)),
                if (!folded.contains(c) && !c.deleted && c.sticker != null && !ref.read(readingProvider)) Sticker(c.sticker!, size: 60),
                if (!folded.contains(c) && !c.deleted && c.image != null) PostImage(c.image!),
                if (!folded.contains(c) && !c.deleted && c.video != null) PostVideo(c.video!, key: ValueKey(c.video)),
                if (!c.deleted && c.id != null && widget.post.id != null) GiftChips(postId: widget.post.id!, id: c.id!),
                if (!folded.contains(c) && !c.deleted)
                  SizedBox(width: double.infinity, child: Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    if (online && c.id != null && ref.read(storeProvider).user != null && !own(c))
                      CupertinoButton(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          onPressed: () => sync(context, () async {
                                await api('comments/${c.id}/convinced', {});
                                await loadComments(ref.read(storeProvider), widget.post);
                              }),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(c.convincedMe ? CupertinoIcons.lightbulb_fill : CupertinoIcons.lightbulb, size: 18,
                                semanticLabel: t(context, 'Convinced me', 'أقنعني')),
                            if (c.convinced > 0) Text(' ${c.convinced}'),
                          ]))
                    else if (c.convinced > 0)
                      Text('💡 ${c.convinced}'),
                    CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        onPressed: () => menu(c),
                        child: Icon(CupertinoIcons.ellipsis, size: 18, semanticLabel: t(context, 'More', 'المزيد'))),
                    CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        onPressed: () => setState(() => replyTo = c),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(CupertinoIcons.reply, size: 18),
                          const SizedBox(width: 4),
                          Text(t(context, 'Reply', 'رد')),
                        ])),
                    arrow(c, 1, CupertinoIcons.arrow_up_circle, 'Ripple Up', yellow),
                    Ripple(c.vote, child: Text(contest || c.scoreHidden ? '•' : '${c.total}')),
                    arrow(c, -1, CupertinoIcons.arrow_down_circle, 'Ripple Down', violet),
                  ])),
              ]),
            ),
          ),
          if (!folded.contains(c)) ...tree(c.replies, depth + 1),
        ]
      ];

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text('p/${widget.post.pond}')),
        child: SafeArea(child: Column(children: [
          // A large cache keeps off-screen comments laid out, so "next" can find them.
          Expanded(child: ListView(controller: scroll, cacheExtent: 100000, padding: const EdgeInsets.all(16), children: [
            if (widget.post.id == null)
              PostCard(widget.post, full: true)
            else ...[
              // The post swells when a gift lands on it.
              Swell(
                  value: giftTotal(ref.watch(contentGifts(widget.post.id!)).valueOrNull, widget.post.id!),
                  child: PostCard(widget.post, full: true)),
              GiftChips(postId: widget.post.id!, id: widget.post.id!),
            ],
            const SizedBox(height: 12),
            if (online && widget.post.id != null && widget.post.author == ref.read(storeProvider).user)
              CupertinoButton(
                  onPressed: () async {
                    final text = await ask(context, t(context, 'What happened? (empty to remove)', 'ماذا حدث بعد ذلك؟ (فارغ للحذف)'), widget.post.outcome ?? '');
                    if (text == null || !context.mounted) return;
                    await sync(context, () async {
                      await api('posts/${widget.post.id}/outcome', {'text': text});
                      ref.read(storeProvider).change(() => widget.post.outcome = text.trim().isEmpty ? null : text.trim());
                    });
                  },
                  child: Text(t(context, 'Tell what happened', 'أخبرهم بما حدث'))),
            if (widget.post.author == ref.read(storeProvider).user)
              CupertinoButton(onPressed: pickMode, child: Text(t(context, 'Comment mode', 'وضع التعليقات'))),
            if (contest)
              Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(t(context, 'Contest mode: random order, scores hidden.', 'وضع المسابقة: ترتيب عشوائي والنقاط مخفية.'),
                      textAlign: TextAlign.center)),
            ...highlights(),
            if (newCount(widget.post.comments) > 0)
              Text(t(context, 'New since your last visit: ${newCount(widget.post.comments)}',
                      'جديد من آخر زيارة: ${newCount(widget.post.comments)}'),
                  style: const TextStyle(color: pink, fontWeight: FontWeight.w700)),
            if (!contest)
              Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: pickOrder,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(CupertinoIcons.slider_horizontal_3, size: 18),
                        const SizedBox(width: 8),
                        Text('${t(context, 'Sort', 'الفرز')}: ${orders(context).firstWhere((o) => o.$1 == '$order').$3}'),
                      ]))),
            if (online && widget.post.comments.length >= 4) CupertinoButton(
                onPressed: () => sync(context, () async {
                      final lang = Localizations.localeOf(context).languageCode;
                      final r = await api('posts/${widget.post.id}/summary?lang=$lang');
                      if (!context.mounted) return;
                      await showCupertinoModalPopup<void>(
                          context: context,
                          builder: (c) => CupertinoActionSheet(
                                title: Text(t(context, 'AI summary, may contain mistakes', 'ملخص بالذكاء الاصطناعي وقد يخطئ')),
                                message: Text(r['text']),
                                cancelButton: CupertinoActionSheetAction(
                                    onPressed: () => Navigator.pop(c), child: Text(t(context, 'Close', 'إغلاق'))),
                              ));
                    }),
                child: Text(t(context, 'Summarize discussion', 'لخّص المناقشة'))),
            if (widget.post.comments.isEmpty)
              Padding(padding: const EdgeInsets.all(24), child: Column(children: [
                const Bloop(size: 80, mood: Mood.sleepy),
                Text(t(context, 'No comments yet. Start the ripple.', 'لا توجد تعليقات بعد. ابدأ أنت الموجة.'),
                    textAlign: TextAlign.center),
              ])),
            const AdSlot('post'),
            if (widget.post.comments.length >= 5)
              Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: CupertinoSearchTextField(
                      placeholder: t(context, 'Search comments', 'ابحث في التعليقات'),
                      onChanged: (v) => setState(() => query = v.trim().toLowerCase()))),
            if (query.isNotEmpty && !widget.post.comments.any((c) => commentMatches(c, query)))
              Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(t(context, 'No matching comments.', 'لا توجد تعليقات مطابقة.'), textAlign: TextAlign.center)),
            ...tree(widget.post.comments, 0),
          ])),
          if (widget.post.comments.length > 1)
            Align(
                alignment: AlignmentDirectional.centerEnd,
                child: CupertinoButton(
                    onPressed: nextComment,
                    child: Text(t(context, 'Next comment ↓', 'التعليق التالي ↓')))),
          if (replyTo != null)
            CupertinoButton(
                onPressed: () => setState(() => replyTo = null),
                child: Text('${t(context, 'Cancel reply to', 'إلغاء الرد على')} ${replyTo!.author}')),
          if (online && !widget.post.locked && ref.read(storeProvider).user != null) CupertinoButton(
              onPressed: () => sync(context, () async {
                    final name = await uploadVideo();
                    if (name != null && mounted) await send('', null, const [], name);
                  }),
              child: Text(t(context, 'Reply with a video', 'رد بفيديو'))),
          if (online && !widget.post.locked && ref.read(storeProvider).user != null) CupertinoButton(
              onPressed: () => sync(context, () async {
                    final name = await uploadImage();
                    if (name != null && mounted) await send('', null, const [], null, name);
                  }),
              child: Text(t(context, 'Reply with a photo', 'رد بصورة'))),
          if (!widget.post.locked)
            CupertinoButton(
                onPressed: () async {
                  final reply = await pickReply(context, ref.read(storeProvider), input.text);
                  if (reply == null || !mounted) return;
                  input.text = reply;
                  typed(reply);
                },
                child: Text(t(context, 'Quick replies', 'ردود جاهزة'))),
          // Live preview of the effects before sending.
          if (spans.isNotEmpty) Padding(padding: const EdgeInsets.all(8), child: FxText(input.text, spans)),
          Padding(
            padding: const EdgeInsets.all(8),
            child: CupertinoTextField(
              controller: input,
              maxLength: 5000,
              enabled: !widget.post.locked,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28), border: Border.all(color: CupertinoColors.systemGrey.withValues(alpha: .4))),
              onChanged: typed,
              prefix: TextFieldTapRegion(
                  child: CupertinoButton(
                      onPressed: pickEffect,
                      child: const Icon(CupertinoIcons.sparkles, semanticLabel: 'Text effects'))),
              suffix: CupertinoButton(
                  onPressed: () async {
                    if (ref.read(storeProvider).user == null) {
                      _open(context, const SignUp());
                      return;
                    }
                    final name = await pickSticker(context);
                    if (name == null || !mounted) return;
                    final s = ref.read(storeProvider);
                    if (online) {
                      send('', name);
                    } else {
                      s.change(() => (replyTo?.replies ?? widget.post.comments)
                          .add(Comment(s.user!, '')..sticker = name));
                    }
                  },
                  child: const Icon(CupertinoIcons.smiley, semanticLabel: 'Stickers')),
              placeholder: widget.post.locked
                  ? t(context, 'Comments are locked', 'التعليقات مقفلة')
                  : t(context, 'Join the conversation', 'انضم للمحادثة'),
              onSubmitted: (_) => submit(),
            ),
          ),
        ])),
      );
}

class Composer extends ConsumerStatefulWidget {
  const Composer({super.key, this.initialText = '', this.initialSpans = const [], this.initialPond});
  final String? initialPond;
  final String initialText;
  final List<Span> initialSpans;
  @override
  ConsumerState<Composer> createState() => _ComposerState();
}

class _ComposerState extends ConsumerState<Composer> {
  final input = TextEditingController();
  var spans = <Span>[];
  var old = '';
  late var pond = widget.initialPond ?? 'gaming';
  String? image, video;
  var ai = false;
  String? sticker;
  var sending = false;
  String? flair;
  var delay = 0;
  final linkInput = TextEditingController(), pollInput = TextEditingController();
  var images = <String>[];
  var pollDays = 0;
  var hideResults = false;
  var pollMulti = false;
  final seriesInput = TextEditingController();
  final optionImages = <String, String>{}; // poll option to picture
  List<String> get options => pollInput.text.split('\n').map((o) => o.trim()).where((o) => o.isNotEmpty).toList();
  final altInputs = <String, TextEditingController>{};
  TextEditingController altFor(String name) => altInputs.putIfAbsent(name, TextEditingController.new);
  List<String> get pictures => [if (image != null) image!, ...images];
  int? draftId;
  String? savedState; // what the last saved draft holds
  bool get savedNote => savedState != null && savedState == snapshot();

  /// Everything a draft keeps, to tell whether something changed since saving.
  String snapshot() => [pond, input.text, sticker, flair, linkInput.text, pollInput.text, delay, ...pictures, video, ai,
        pollDays, hideResults, pollMulti, seriesInput.text, ...optionImages.values, for (final n in pictures) altFor(n).text,
        for (final e in spans) '${e.start}-${e.end}-${e.fx.name}'].join('\u0000');

  /// A photo, poll or link with no text yet is still work worth keeping.
  bool get hasWork =>
      input.text.trim().isNotEmpty || linkInput.text.trim().isNotEmpty || pollInput.text.trim().isNotEmpty ||
      pictures.isNotEmpty || video != null || sticker != null;

  Future<void> saveDraft() async {
    final state = snapshot();
    final id = draftId ??= DateTime.now().millisecondsSinceEpoch;
    await putDraft(ref.read(storeProvider).user, Draft(id: id, pond: pond, text: input.text, spans: spans,
        sticker: sticker, flair: flair, link: linkInput.text, poll: pollInput.text, delay: delay,
        image: image, images: images, video: video, ai: ai, pollDays: pollDays, hideResults: hideResults, pollMulti: pollMulti, series: seriesInput.text, optionImages: {...optionImages},
        alts: {for (final n in pictures) n: altFor(n).text}));
    if (mounted) setState(() => savedState = state);
  }

  Future<void> openDrafts() async {
    final d = await Navigator.of(context).push(CupertinoPageRoute<Draft>(
        builder: (_) => Drafts(ref.read(storeProvider).user)));
    if (d == null || !mounted) return;
    setState(() {
      draftId = d.id;
      pond = d.pond;
      input.text = old = d.text;
      spans = [...d.spans];
      sticker = d.sticker;
      flair = d.flair;
      linkInput.text = d.link;
      pollInput.text = d.poll;
      delay = d.delay;
      image = d.image;
      video = d.video;
      ai = d.ai;
      images = [...d.images];
      pollDays = d.pollDays;
      hideResults = d.hideResults;
      pollMulti = d.pollMulti;
      seriesInput.text = d.series;
      optionImages
        ..clear()
        ..addAll(d.optionImages);
      for (final e in d.alts.entries) {
        altFor(e.key).text = e.value;
      }
      savedState = snapshot();
    });
  }

  @override
  void initState() {
    super.initState();
    input.text = old = widget.initialText;
    spans = [...widget.initialSpans];
  }

  @override
  void dispose() {
    input.dispose();
    linkInput.dispose();
    pollInput.dispose();
    seriesInput.dispose();
    for (final c in altInputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  void changed(String now) => setState(() {
        spans = shiftSpans(old, now, spans);
        old = now;
      });

  void apply(Fx fx) {
    final r = input.selection;
    if (!r.isValid || r.isCollapsed) return;
    final next = addSpan(spans, input.text, r.start, r.end, fx, 5);
    if (next != null) setState(() => spans = next);
  }

  /// Typed text that is not in a draft yet is not thrown away by going back.
  Future<void> leave() async {
    final choice = await showCupertinoDialog<String>(
        context: context,
        builder: (c) => CupertinoAlertDialog(title: Text(t(c, 'Keep this post?', 'تحتفظ بالمنشور؟')), actions: [
              CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(c, 'save'), child: Text(t(c, 'Save draft', 'حفظ كمسودة'))),
              CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.pop(c, 'drop'), child: Text(t(c, 'Discard', 'تجاهل'))),
              CupertinoDialogAction(onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
            ]));
    if (choice == null || !mounted) return;
    if (choice == 'save') {
      try {
        await saveDraft();
      } catch (e) {
        debugPrint('$e');
        if (mounted) toast(context, t(context, 'Could not save', 'تعذر الحفظ'));
        return;
      }
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !hasWork || savedNote,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) leave();
        },
        child: _editor(context),
      );

  Widget _editor(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(
          middle: Text(t(context, 'New post', 'منشور جديد')),
          trailing: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: sending || input.text.trim().isEmpty
                ? null
                : () async {
                    final s = ref.read(storeProvider);
                    // Templates and the keyboard shortcut open this page signed out too.
                    if (s.user == null) {
                      _open(context, const SignUp());
                      return;
                    }
                    final post = Post(pond, s.user!, input.text, fx: spans)..sticker = sticker
                      ..image = image
                      ..video = video
                      ..ai = ai
                      ..flair = flair
                      ..link = linkInput.text.trim().isEmpty ? null : linkInput.text.trim()
                      ..images = images
                      ..poll = pollInput.text.split('\n').map((o) => o.trim()).where((o) => o.isNotEmpty).toList();
                    if (post.poll.length == 1 || post.poll.length > 6) {
                      showCupertinoDialog<void>(context: context, barrierDismissible: true,
                          builder: (c) => CupertinoAlertDialog(content: Text(t(c, 'A poll needs 2-6 options.', 'الاستطلاع يحتاج من 2 إلى 6 اختيارات.'))));
                      return;
                    }
                    post.counts = List.filled(post.poll.length, 0);
                    post.alts = [for (final n in pictures) altFor(n).text.trim()];
                    post.at = DateTime.now();
                    post.series = seriesInput.text.trim();
                    if (post.poll.any(optionImages.containsKey)) {
                      post.pollImages = [for (final o in post.poll) optionImages[o] ?? ''];
                    }
                    post.pollMulti = pollMulti && post.poll.isNotEmpty;
                    if (post.poll.isNotEmpty && pollDays > 0) {
                      post.pollEndsAt = DateTime.now().add(Duration(hours: delay, days: pollDays));
                      post.pollSealed = hideResults;
                    }
                    var ok = !online;
                    var held = false;
                    setState(() => sending = true);
                    await sync(context, () async {
                      // The server handles membership for ordinary posts itself.
                      if (pond != profilePond) await api('ponds/$pond/join', {});
                      final r = await api('ponds/$pond/posts',
                          {'text': post.text, 'effects': spansJson(post.fx), 'sticker': post.sticker, 'image': post.image, 'video': post.video, 'ai': post.ai,
                           'images': post.images, 'link': post.link, 'poll': post.poll,
                           'flair': post.flair, 'delayHours': delay, 'alts': post.alts,
                           'pollDays': post.poll.isEmpty ? 0 : pollDays, 'hideResults': hideResults, 'pollMulti': post.pollMulti, 'series': post.series, 'pollImages': post.pollImages});
                      post.id = r['id'];
                      held = r['held'] == true;
                      ok = true;
                    });
                    if (!mounted) return;
                    setState(() => sending = false);
                    if (!ok) return;
                    // A published draft is no longer a draft.
                    // The post is already out: a storage error must not keep this page open.
                    if (draftId != null) {
                      try {
                        await removeDraft(s.user, draftId!);
                      } catch (e) {
                        debugPrint('$e');
                      }
                    }
                    if (!context.mounted) return;
                    // A scheduled post appears in the feed when its time comes.
                    if (held) toast(context, t(context, 'Waiting for a moderator’s approval', 'في انتظار موافقة المشرف'));
                    if (delay == 0 && !held) s.change(() => s.posts.add(post));
                    Navigator.pop(context);
                  },
            child: Text(t(context, 'Post', 'نشر')),
          ),
        ),
        child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
          Wrap(children: [
            for (final p in [profilePond, ...ref.watch(storeProvider).ponds.keys.where((p) => p != profilePond)])
              CupertinoButton(
                  padding: const EdgeInsets.all(8),
                  onPressed: () => setState(() => pond = p),
                  child: Text('${pond == p ? '✓ ' : ''}p/$p')),
          ]),
          if ((ref.watch(storeProvider).ponds[pond] ?? '').isNotEmpty)
            Glass(blur: false, child: Text(ref.watch(storeProvider).ponds[pond]!)),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            CupertinoButton(
                onPressed: saveDraft,
                child: Text(savedNote ? t(context, 'Draft saved ✓', 'تم الحفظ ✓') : t(context, 'Save draft', 'حفظ مسودة'))),
            CupertinoButton(onPressed: openDrafts, child: Text(t(context, 'My drafts', 'مسوداتي'))),
          ]),
          const SizedBox(height: 12),
          // The chosen pond's rules stay in view while writing.
          if ((ref.watch(storeProvider).ponds[pond] ?? '').isNotEmpty)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: Glass(blur: false, child: Text(
                '${t(context, 'Pond rules', 'قواعد البركة')}\n${ref.watch(storeProvider).ponds[pond]}',
                style: const TextStyle(fontSize: 13)))),
          CupertinoTextField(controller: input, onChanged: changed, maxLines: 5, maxLength: 10000,
              placeholder: t(context, 'Write, select a word, pick an effect', 'اكتب ثم حدد كلمة واختر تأثيراً')),
          TextFieldTapRegion(child: Wrap(children: [
            for (final fx in Fx.values)
              CupertinoButton(padding: const EdgeInsets.all(8), onPressed: () => apply(fx), child: Text(fxName(context, fx))),
          ])),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('${spans.length}/5'),
            Text('${input.text.characters.length}/10000', style: const TextStyle(color: CupertinoColors.systemGrey)),
          ]),
          const SizedBox(height: 12),
          Glass(child: FxText(input.text, spans)),
          if (image != null) PostImage(image!, alt: altFor(image!).text),
          if (video != null) PostVideo(video!, key: ValueKey(video)),
          if (video != null) CupertinoButton(
              onPressed: () => setState(() => video = null),
              child: Text(t(context, 'Remove video', 'إزالة الفيديو'))),
          for (final n in images) PostImage(n, alt: altFor(n).text),
          for (final (i, n) in pictures.indexed) ...[
            CupertinoButton(
                onPressed: () => setState(() {
                      images = [...images];
                      if (n == image) {
                        image = images.isEmpty ? null : images.removeAt(0);
                      } else {
                        images.remove(n);
                      }
                    }),
                child: Text(t(context, 'Remove photo ${i + 1}', 'إزالة الصورة ${i + 1}'))),
            Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CupertinoTextField(
                    controller: altFor(n),
                    maxLength: 200,
                    placeholder: t(context, 'Describe photo ${i + 1} for screen readers', 'صف الصورة ${i + 1} لقارئ الشاشة'))),
          ],
          CupertinoTextField(controller: linkInput, keyboardType: TextInputType.url, autocorrect: false, onChanged: (_) => setState(() {}),
              placeholder: t(context, 'Link (https://...)', 'رابط (https://...)')),
          const SizedBox(height: 8),
          CupertinoTextField(controller: pollInput, maxLines: 4,
              placeholder: t(context, 'Poll: one option per line (optional)', 'استطلاع: اختيار في كل سطر (اختياري)'), onChanged: (_) => setState(() {})),
          if (pollInput.text.trim().isNotEmpty) ...[
            if (online)
              for (final o in options.take(6))
                CupertinoListTile(
                    title: Text(o),
                    leading: optionImages[o] == null ? const Icon(CupertinoIcons.photo) : PostThumb(optionImages[o]!),
                    additionalInfo: Text(optionImages[o] == null ? t(context, 'Add photo', 'أضف صورة') : t(context, 'Remove', 'إزالة')),
                    onTap: () => sync(context, () async {
                          if (optionImages.containsKey(o)) {
                            setState(() => optionImages.remove(o));
                            return;
                          }
                          final name = await uploadImage();
                          if (mounted && name != null) setState(() => optionImages[o] = name);
                        })),
            Row(children: [
              Expanded(child: Text(t(context, 'Allow several choices', 'السماح بأكثر من اختيار'))),
              CupertinoSwitch(value: pollMulti, onChanged: (v) => setState(() => pollMulti = v)),
            ]),
            Padding(padding: const EdgeInsets.all(8), child: Text(t(context, 'Poll length', 'مدة الاستطلاع'))),
            CupertinoSlidingSegmentedControl<int>(
              groupValue: pollDays,
              onValueChanged: (v) => setState(() {
                pollDays = v!;
                if (v == 0) hideResults = false;
              }),
              children: {
                0: Text(t(context, 'No end', 'مفتوح')), 1: Text(t(context, '1 day', 'يوم')),
                3: Text(t(context, '3 days', '3 أيام')), 7: Text(t(context, 'Week', 'أسبوع')),
              },
            ),
            if (pollDays > 0)
              Row(children: [
                Expanded(child: Text(t(context, 'Hide results until it ends', 'إخفاء النتائج حتى النهاية'))),
                CupertinoSwitch(value: hideResults, onChanged: (v) => setState(() => hideResults = v)),
              ]),
          ],
          const SizedBox(height: 8),
          CupertinoTextField(controller: seriesInput, maxLength: 40,
              placeholder: t(context, 'Series name (optional)', 'اسم السلسلة (اختياري)')),
          Wrap(children: [
            for (final f in ['Question', 'Discussion', 'News', 'Meme', 'AMA'])
              CupertinoButton(
                  padding: const EdgeInsets.all(8),
                  onPressed: () => setState(() => flair = flair == f ? null : f),
                  child: Text('${flair == f ? '✓ ' : ''}$f')),
          ]),
          if (online) CupertinoSlidingSegmentedControl<int>(
            groupValue: delay,
            onValueChanged: (v) => setState(() => delay = v!),
            children: {0: Text(t(context, 'Now', 'الآن')), 1: const Text('+1h'), 6: const Text('+6h'), 24: const Text('+24h')},
          ),
          if (online && images.length < 3) CupertinoButton(
              onPressed: () => sync(context, () async {
                    final name = await uploadImage(edit: (b) async {
                      final edited = await editPhoto(context, b);
                      if (edited == null || !context.mounted) return null;
                      return decorate(context, edited);
                    });
                    if (!mounted || name == null) return;
                    setState(() {
                      if (image == null) {
                        image = name;
                      } else {
                        images = [...images, name];
                      }
                    });
                  }),
              child: Text(t(context, 'Add photo', 'أضف صورة'))),
          if (online && images.length < 3) CupertinoButton(
              onPressed: () => sync(context, () async {
                    final bytes = await makeMeme(context);
                    if (bytes == null) return;
                    final name = await uploadBytes(bytes);
                    if (!mounted) return;
                    setState(() {
                      if (image == null) {
                        image = name;
                      } else {
                        images = [...images, name];
                      }
                    });
                  }),
              child: Text(t(context, 'Make a meme', 'اصنع ميم'))),
          if (online && video == null) CupertinoButton(
              onPressed: () => sync(context, () async {
                    final name = await uploadVideo();
                    if (mounted && name != null) setState(() => video = name);
                  }),
              child: Text(t(context, 'Add video', 'أضف فيديو'))),
          if (image != null || video != null) Row(children: [
            Expanded(child: Text(t(context, 'Photo or video made with AI', 'الصورة أو الفيديو من صنع الذكاء الاصطناعي'))),
            CupertinoSwitch(value: ai, onChanged: (v) => setState(() => ai = v)),
          ]),
          if (sticker != null) Sticker(sticker!),
          CupertinoButton(
              onPressed: () async {
                final name = await pickSticker(context);
                if (!mounted || name == null) return;
                play(ref, 'bloop');
                setState(() => sticker = name);
              },
              child: Text(t(context, 'Add sticker', 'أضف ملصقاً'))),
        ])),
      );
}

class SeriesPage extends ConsumerStatefulWidget {
  const SeriesPage(this.author, this.series, {super.key});
  final String author, series;
  @override
  ConsumerState<SeriesPage> createState() => _SeriesState();
}

class _SeriesState extends ConsumerState<SeriesPage> {
  List<Post>? posts;

  Future<void> load() => sync(context, () async {
        final list = await loadSeries(ref.read(storeProvider), widget.author, widget.series);
        if (mounted) setState(() => posts = list);
      });

  @override
  void initState() {
    super.initState();
    if (!online) posts = ref.read(storeProvider).posts.where((p) => p.author == widget.author && p.series == widget.series).toList();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeProvider);
    final shown = posts?.where((p) => s.visible.contains(p)).toList();
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text('📚 ${widget.series}')),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        if (shown == null) CupertinoButton(onPressed: load, child: Text(t(context, 'Load', 'تحميل'))),
        if (shown != null && shown.isEmpty)
          Padding(padding: const EdgeInsets.all(32), child: Text(t(context, 'Nothing here.', 'لا يوجد شيء.'), textAlign: TextAlign.center)),
        for (final p in shown ?? const <Post>[]) PostCard(p, key: ObjectKey(p)),
      ])),
    );
  }
}

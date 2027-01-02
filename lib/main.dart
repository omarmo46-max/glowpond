import 'search_page.dart';
import 'linked.dart';
import 'app_lock.dart';
import 'tools.dart';
import 'motion.dart';
import 'interests.dart';
import 'words.dart';
import 'dart:async';
import 'welcome.dart';
import 'packs.dart';
import 'wallet.dart';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'browse.dart';
import 'consent.dart';
import 'device.dart';
import 'feedback.dart';
import 'shell_ui.dart';
import 'sticker_store.dart';
import 'errors.dart';
import 'email.dart';
import 'extras_pages.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app_icon.dart';
import 'accounts.dart';
import 'gifts.dart';
import 'api.dart';
import 'blocked.dart';
import 'info.dart';
import 'me.dart';
import 'models.dart';
import 'moderation.dart';
import 'ponds.dart';
import 'profile.dart';
import 'bloop.dart';
import 'chat.dart';
import 'community.dart';
import 'feed.dart';
import 'loading.dart';
import 'session.dart';
import 'social.dart';
import 'prefs.dart';
import 'sounds.dart';
import 'two_factor.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final box = ProviderContainer();
  await keepSettings(box);
  await initPacks();
  reportErrors();
  runApp(UncontrolledProviderScope(container: box, child: const GlowpondApp()));
}

class _Scroll extends CupertinoScrollBehavior {
  const _Scroll();
  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
}

class GlowpondApp extends ConsumerStatefulWidget {
  const GlowpondApp({super.key});
  @override
  ConsumerState<GlowpondApp> createState() => _AppState();
}

class _AppState extends ConsumerState<GlowpondApp> {
  bool splash = true;
  final nav = GlobalKey<NavigatorState>();
  String? lastUser;
  String? celebrating; // set only by a sign-in made now, never by a restored session
  Timer? party;
  Timer? rest;
  int minutes = 0; // minutes with the app in front

  @override
  void dispose() {
    rest?.cancel();
    party?.cancel();
    super.dispose();
  }

  void endParty() {
    party?.cancel();
    if (mounted) setState(() => celebrating = null);
    // New people pick what they like right after the welcome.
    final s = ref.read(storeProvider);
    if (mounted && s.user != null && s.joined.isEmpty && s.ponds.isNotEmpty) {
      nav.currentState?.push(CupertinoPageRoute<void>(builder: (_) => const Interests()));
    }
  }
  @override
  void initState() {
    super.initState();
    onExpired = () {
      final s = ref.read(storeProvider);
      s.change(() => s.user = null);
    };
    // Wait for the saved session so signed-in people never see the welcome flash.
    final boot = reload(ref.read(storeProvider)).timeout(const Duration(seconds: 6), onTimeout: () {});
    Future.wait([boot, Future<void>.delayed(const Duration(milliseconds: 1400))]).whenComplete(() {
      if (mounted) setState(() => splash = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ar = ref.watch(arabicProvider);
    // Signing out from any page lands on the welcome screen.
    final user = ref.watch(storeProvider).user;
    if (lastUser != null && user == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => nav.currentState?.popUntil((r) => r.isFirst));
    }
    rest ??= Timer.periodic(const Duration(minutes: 1), (_) {
      if (!ref.read(storeProvider).flags.contains('break') ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.paused) {
        return;
      }
      if (++minutes % 30 != 0) return;
      final c = nav.currentState?.overlay?.context;
      if (c != null) toast(c, t(c, 'Time for a short break 🌙', 'وقت استراحة قصيرة 🌙'));
    });
    if (!splash && lastUser == null && user != null) {
      celebrating = user;
      party?.cancel();
      party = Timer(const Duration(milliseconds: 3200), endParty);
    }
    if (user == null) celebrating = null;
    lastUser = user;
    return CupertinoApp(
      navigatorKey: nav,
      title: 'Glowpond',
      debugShowCheckedModeBanner: false,
      theme: glowTheme(ref.watch(darkProvider), ar, ref.watch(storeProvider).colorTheme),
      scrollBehavior: const _Scroll(),
      locale: Locale(ar ? 'ar' : 'en'),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (c, child) {
        Haptics.on = ref.watch(hapticsProvider);
        return compactUi(c, bigger: ref.watch(bigTextProvider), Builder(builder: (c) => MediaQuery(
        data: MediaQuery.of(c).copyWith(
            disableAnimations: !ref.watch(motionProvider) || MediaQuery.disableAnimationsOf(c),
            ),
        child: Stack(fit: StackFit.expand, children: [
          AppLock(user: ref.watch(storeProvider).user, child: child!),
          if (celebrating != null) Celebrate(celebrating!, onDone: endParty),
        ]),
      )));
      },
      home: splash
          ? const Splash()
          : ref.watch(storeProvider).user == null
              ? const Welcome()
              : ConsentGate(
                  key: ValueKey(ref.watch(storeProvider).user),
                  onDecline: () => signOut(ref.read(storeProvider)),
                  child: const DeepLinks(child: Shell())),
    );
  }
}

/// Tab bar on phones, sidebar on wide windows.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int i = 0;
  @override
  Widget build(BuildContext context) => GiftArrivals(child: layout(context));

  Widget layout(BuildContext context) {
    final items = [
      (CupertinoIcons.house_fill, t(context, 'Home', 'الرئيسية')),
      (CupertinoIcons.circle_grid_hex_fill, 'Ponds'),
      (CupertinoIcons.search, t(context, 'Search', 'بحث')),
      (CupertinoIcons.chat_bubble_2_fill, t(context, 'Chat', 'الدردشة')),
      (CupertinoIcons.gear_solid, t(context, 'Settings', 'الإعدادات')),
    ];
    const pages = [DesktopShortcuts(child: Feed()), Ponds(), Search(), Chats(), Settings()];
    if (MediaQuery.sizeOf(context).width < 700) {
      return FloatingTabs(items: items, pages: pages);
    }
    return CallbackShortcuts(
      // Ctrl or Cmd + 1..5 switches sections on desktop.
      bindings: {
        for (final (n, k) in [LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2, LogicalKeyboardKey.digit3,
            LogicalKeyboardKey.digit4, LogicalKeyboardKey.digit5].indexed) ...{
          SingleActivator(k, control: true): () => setState(() => i = n),
          SingleActivator(k, meta: true): () => setState(() => i = n),
        }
      },
      child: Focus(autofocus: true, child: CupertinoPageScaffold(
      child: Row(children: [
        SizedBox(width: 240, child: SafeArea(child: ListView(children: [
          for (var n = 0; n < items.length; n++)
            CupertinoListTile(
              leading: Icon(items[n].$1), title: Text(items[n].$2),
              backgroundColor: n == i ? violet.withValues(alpha: .25) : null,
              onTap: () {
                if (n == 0 && i == 0) homeTop.value++;
                setState(() => i = n);
              },
            ),
        ]))),
        Expanded(child: pages[i]),
      ]),
    )));
  }
}

class Gallery extends StatelessWidget {
  const Gallery({super.key});
  @override
  Widget build(BuildContext context) {
    final states = [
      (Mood.happy, t(context, 'Nothing here yet. Be the first splash.', 'لا شيء هنا بعد. كن أول من يصنع موجة.')),
      (Mood.surprised, t(context, "Bloop can't find that page.", 'لم يجد Bloop هذه الصفحة.')),
      (Mood.sleepy, t(context, 'The pond froze. Check your connection.', 'تجمدت البركة. تحقق من الإنترنت.')),
      (Mood.sad, t(context, 'Our pipe broke. Try again soon.', 'انكسرت ماسورة عندنا. حاول بعد قليل.')),
      (Mood.party, t(context, 'You leveled up!', 'ارتفع مستواك!')),
    ];
    return CupertinoPageScaffold(
      child: CustomScrollView(slivers: [
        const CupertinoSliverNavigationBar(largeTitle: Text('Bloop')),
        SliverList.list(children: [
          const Padding(padding: EdgeInsets.all(24), child: LilyLoader()),
          for (final s in states)
            Padding(padding: const EdgeInsets.all(16), child: Column(children: [
              Bloop(mood: s.$1),
              Text(s.$2, textAlign: TextAlign.center),
            ])),
          const SizedBox(height: 100),
        ]),
      ]),
    );
  }
}

class Settings extends ConsumerWidget {
  const Settings({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget row(String label, StateProvider<bool> p) => CupertinoListTile(
        title: Text(label),
        trailing: CupertinoSwitch(value: ref.watch(p), onChanged: (v) => ref.read(p.notifier).state = v));
    return CupertinoPageScaffold(
      child: CustomScrollView(slivers: [
        CupertinoSliverNavigationBar(largeTitle: Text(t(context, 'Settings', 'الإعدادات'))),
        SliverToBoxAdapter(child: CupertinoListSection.insetGrouped(header: Text(t(context, 'Appearance', 'المظهر')), children: [
          if (canChangeIcon)
            CupertinoListTile(
                title: Text(t(context, 'App icon', 'أيقونة التطبيق')),
                trailing: const CupertinoListTileChevron(),
                onTap: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => const AppIconPage()))),
          row(t(context, 'Dark mode', 'الوضع الداكن'), darkProvider),
          CupertinoListTile(
              title: Text(t(context, 'Color theme', 'لون التطبيق')),
              subtitle: Text(t(context, palettes[ref.watch(storeProvider).colorTheme % palettes.length].en,
                  palettes[ref.watch(storeProvider).colorTheme % palettes.length].ar)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final (i, p) in palettes.indexed)
                  CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () {
                        Haptics.selectionClick();
                        final s = ref.read(storeProvider);
                        s.change(() => s.colorTheme = i);
                      },
                      child: Icon(
                          ref.watch(storeProvider).colorTheme == i
                              ? CupertinoIcons.check_mark_circled_solid
                              : CupertinoIcons.circle_fill,
                          color: ref.watch(darkProvider) ? p.darkAccent : p.lightAccent,
                          semanticLabel: t(context, p.en, p.ar))),
              ])),
          row(t(context, 'Animations', 'الحركات'), motionProvider),
          row(t(context, 'Larger text', 'خط أكبر'), bigTextProvider),
          row(t(context, 'Vibration', 'الاهتزاز'), hapticsProvider),
        ])),
        SliverToBoxAdapter(child: CupertinoListSection.insetGrouped(header: Text(t(context, 'Home page', 'الصفحة الرئيسية')), children: [
          CupertinoListTile(
              title: Text(t(context, 'Mix ponds in the feed', 'تنويع البرك في الرئيسية')),
              trailing: CupertinoSwitch(
                  value: ref.watch(storeProvider).flags.contains('variety'),
                  onChanged: (on) {
                    final s = ref.read(storeProvider);
                    s.change(() => on ? s.flags.add('variety') : s.flags.remove('variety'));
                  })),
          CupertinoListTile(
              title: Text(t(context, 'Mix post types in the feed', 'تنويع أنواع المنشورات')),
              trailing: CupertinoSwitch(
                  value: ref.watch(storeProvider).flags.contains('mixTypes'),
                  onChanged: (on) {
                    final s = ref.read(storeProvider);
                    s.change(() => on ? s.flags.add('mixTypes') : s.flags.remove('mixTypes'));
                  })),
          row(t(context, 'Compact feed', 'مسافات مضغوطة'), compactProvider),
          row(t(context, 'Reading mode (no avatars or stickers in comments)', 'وضع القراءة (بدون صور وملصقات في التعليقات)'), readingProvider),
        ])),
        SliverToBoxAdapter(child: CupertinoListSection.insetGrouped(header: Text(t(context, 'General', 'عام')), children: [
          row(t(context, 'Data saver (still stickers)', 'توفير البيانات (ملصقات ثابتة)'), dataSaverProvider),
          row('العربية', arabicProvider),
        ])),
        SliverToBoxAdapter(child: CupertinoListSection.insetGrouped(header: Text(t(context, 'Account', 'الحساب')), children: [
          if (ref.watch(storeProvider).user != null)
            _nav(context, CupertinoIcons.person_crop_circle, t(context, 'My page', 'صفحتي'), () => UserPage(ref.read(storeProvider).user!)),
          if (online && ref.watch(storeProvider).user != null)
            _nav(context, CupertinoIcons.tray, t(context, 'Inbox', 'الوارد'), () => const Inbox()),
          _nav(context, CupertinoIcons.smiley, t(context, 'My avatar', 'الأفاتار'), () => const AvatarMaker()),
          if (online && ref.watch(storeProvider).user != null)
            _nav(context, CupertinoIcons.person_2, t(context, 'Accounts', 'الحسابات'), () => Accounts(ref.read(storeProvider))),
          if (online && ref.watch(storeProvider).user != null)
            _nav(context, CupertinoIcons.mail, t(context, 'Change email', 'تغيير البريد الإلكتروني'), () => const ChangeEmail()),
          if (online && ref.watch(storeProvider).user != null && !ref.watch(storeProvider).verified)
            _nav(context, CupertinoIcons.checkmark_seal, t(context, 'Verify email', 'تأكيد البريد الإلكتروني'), () => VerifyEmail(ref.read(storeProvider))),
        ])),
        SliverToBoxAdapter(child: CupertinoListSection.insetGrouped(header: Text(t(context, 'Security', 'الأمان')), children: [
          if (online && ref.watch(storeProvider).user != null)
            _nav(context, CupertinoIcons.lock, t(context, 'Change password', 'تغيير كلمة المرور'), () => const ChangePassword()),
          if (ref.watch(storeProvider).user != null)
            _nav(context, CupertinoIcons.lock_shield, t(context, 'Two-factor sign-in', 'التحقق بخطوتين'), () => const TwoFactorPage()),
          if (online && ref.watch(storeProvider).user != null)
            _nav(context, CupertinoIcons.link, t(context, 'Linked accounts', 'الحسابات المربوطة'), () => const LinkedAccounts()),
          if (ref.watch(storeProvider).user != null)
            _nav(context, CupertinoIcons.lock_fill, t(context, 'App lock (code)', 'قفل التطبيق برمز'), () => PinSetup(ref.read(storeProvider).user!)),
          if (online && ref.watch(storeProvider).user != null)
            _nav(context, CupertinoIcons.shield, t(context, 'Account and safety', 'الحساب والأمان'), () => AccountSafety(ref.read(storeProvider))),
        ])),
        SliverToBoxAdapter(child: CupertinoListSection.insetGrouped(header: Text(t(context, 'Privacy and content', 'الخصوصية والمحتوى')), children: [
          _nav(context, CupertinoIcons.hand_raised, t(context, 'Blocked and muted', 'المحظورون والمكتومون'), () => const BlockedUsers()),
          _nav(context, CupertinoIcons.slider_horizontal_3, t(context, 'Feed filters and muting', 'الفلاتر والكتم'), () => const MutedWords()),
          _nav(context, CupertinoIcons.eye_slash, t(context, 'Hidden posts', 'المنشورات المخفية'), () => const HiddenPosts()),
          if (online && ref.watch(storeProvider).user != null)
            _nav(context, CupertinoIcons.arrow_counterclockwise, t(context, 'Removed posts and appeals', 'المنشورات المُزالة والاستئناف'), () => const Moderation()),
        ])),
        SliverToBoxAdapter(child: CupertinoListSection.insetGrouped(header: Text(t(context, 'Discover', 'الاستكشاف')), children: [
          _nav(context, CupertinoIcons.compass, t(context, 'Tools', 'الأدوات'), () => const Tools()),
          _nav(context, CupertinoIcons.search, t(context, 'Explore', 'استكشاف'), () => const Explore()),
          _nav(context, CupertinoIcons.drop, t(context, 'Ponds', 'البرك'), () => const Ponds()),
          _nav(context, CupertinoIcons.creditcard, t(context, 'My wallet', 'محفظتي'), () => const WalletPage()),
          _nav(context, CupertinoIcons.square_stack_3d_up, t(context, 'Sticker store', 'متجر الملصقات'), () => const StickerStore()),
          CupertinoListTile(
              leading: const Icon(CupertinoIcons.flame),
              title: Text(t(context, 'Daily streak', 'أيامك المتتالية')),
              trailing: Text('🔥 ${streak(ref.watch(storeProvider).days, DateTime.now())}')),
          _nav(context, CupertinoIcons.bubble_left, 'Bloop', () => const Gallery()),
        ])),
        SliverToBoxAdapter(child: CupertinoListSection.insetGrouped(header: Text(t(context, 'Sounds', 'الأصوات')), children: [
          row(t(context, 'Play sounds', 'تشغيل الأصوات'), soundProvider),
          if (ref.watch(soundProvider))
            CupertinoListTile(
                title: Text(t(context, 'Tap sound', 'صوت الضغط')),
                trailing: CupertinoSlidingSegmentedControl<String>(
                  groupValue: ref.watch(storeProvider).tapSound,
                  onValueChanged: (v) {
                    final s = ref.read(storeProvider);
                    s.change(() => v == 'bloop' ? s.flags.add('tap:bloop') : s.flags.remove('tap:bloop'));
                    play(ref, v!);
                  },
                  children: {'drop': Text(t(context, 'Drop', 'قطرة')), 'bloop': const Text('Bloop')},
                )),
        ])),
        SliverToBoxAdapter(child: CupertinoListSection.insetGrouped(header: Text(t(context, 'Help and information', 'المساعدة والمعلومات')), children: [
          if (online && ref.watch(storeProvider).user != null)
            CupertinoListTile(
                leading: const Icon(CupertinoIcons.paperplane),
                title: Text(t(context, 'Send a complaint', 'إرسال شكوى أو اقتراح')),
                onTap: () => sendFeedback(context)),
          _nav(context, CupertinoIcons.doc_text, t(context, 'Community rules', 'قواعد المجتمع'), () => const InfoPage.rules()),
          _nav(context, CupertinoIcons.hand_raised_fill, t(context, 'Privacy', 'الخصوصية'), () => const InfoPage.privacy()),
          CupertinoListTile(
                leading: const Icon(CupertinoIcons.question_circle),
                title: Text(t(context, 'Bloop tour', 'جولة Bloop')),
                onTap: () => tour(context)),
          if (online && ref.watch(storeProvider).user != null)
            CupertinoListTile(
                leading: const Icon(CupertinoIcons.arrow_down_doc),
                title: Text(t(context, 'Copy my data', 'نسخ بياناتي')),
                onTap: () => exportData(context)),
          if (!online)
            _nav(context, CupertinoIcons.flag, t(context, 'Mod queue', 'طابور البلاغات'), () => const ModQueue()),
        ])),
        if (ref.watch(storeProvider).user != null)
        SliverToBoxAdapter(child: CupertinoListSection.insetGrouped(header: Text(t(context, 'Session', 'الجلسة')), children: [
          CupertinoListTile(
                leading: const Icon(CupertinoIcons.square_arrow_right),
                title: Text(t(context, 'Log out', 'تسجيل الخروج')),
                onTap: () async {
                  if (await sure(context, t(context, 'Log out?', 'تسجيل الخروج؟'), t(context, 'Log out', 'خروج')) && context.mounted) {
                    await signOut(ref.read(storeProvider));
                  }
                }),
          CupertinoListTile(
                leading: const Icon(CupertinoIcons.pause_circle),
                title: Text(t(context, 'Pause account', 'إيقاف الحساب مؤقتاً')),
                onTap: () => pauseAccount(context, ref.read(storeProvider))),
          CupertinoListTile(
                leading: const Icon(CupertinoIcons.trash),
                title: Text(t(context, 'Delete account', 'حذف الحساب'), style: const TextStyle(color: CupertinoColors.systemRed)),
                onTap: () => deleteAccount(context, ref.read(storeProvider))),
        ])),
      ]),
    );
  }
}

/// A settings row that opens a page: icon, title and chevron.
Widget _nav(BuildContext context, IconData icon, String title, Widget Function() page) => CupertinoListTile(
    leading: Icon(icon),
    title: Text(title),
    trailing: const CupertinoListTileChevron(),
    onTap: () => Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(builder: (_) => page())));

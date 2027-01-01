import 'linked.dart';
import 'app_lock.dart';
import 'tools.dart';
import 'motion.dart';
import 'interests.dart';
import 'words.dart';
import 'dart:async';
import 'welcome.dart';
import 'packs.dart';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'browse.dart';
import 'consent.dart';
import 'device.dart';
import 'shell_ui.dart';
import 'sticker_store.dart';
import 'errors.dart';
import 'email.dart';
import 'extras_pages.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'account.dart';
import 'accounts.dart';
import 'gifts.dart';
import 'admin.dart';
import 'admin_ads.dart';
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
        return MediaQuery(
        data: MediaQuery.of(c).copyWith(
            disableAnimations: !ref.watch(motionProvider) || MediaQuery.disableAnimationsOf(c),
            // Added on top of the phone's own text size.
            textScaler: ref.watch(bigTextProvider)
                ? TextScaler.linear(MediaQuery.textScalerOf(c).scale(1) * 1.2)
                : MediaQuery.textScalerOf(c)),
        child: Stack(fit: StackFit.expand, children: [
          AppLock(user: ref.watch(storeProvider).user, child: child!),
          if (celebrating != null) Celebrate(celebrating!, onDone: endParty),
        ]),
      );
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
              onTap: () => setState(() => i = n),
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
              title: Text(t(context, 'Show fresh posts in Hot', 'إظهار المنشورات الجديدة في الرائج')),
              trailing: CupertinoSwitch(
                  value: ref.watch(storeProvider).flags.contains('freshChance'),
                  onChanged: (on) {
                    final s = ref.read(storeProvider);
                    s.change(() => on ? s.flags.add('freshChance') : s.flags.remove('freshChance'));
                  })),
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
        SliverToBoxAdapter(child: CupertinoListSection.insetGrouped(header: Text(t(context, 'Account and security', 'الحساب والأمان')), children: [
          if (online && ref.watch(storeProvider).user != null)
            CupertinoListTile(
                leading: const Icon(CupertinoIcons.link),
                title: Text(t(context, 'Linked accounts', 'الحسابات المربوطة')),
                trailing: const CupertinoListTileChevron(),
                onTap: () => Navigator.of(context, rootNavigator: true)
                    .push(CupertinoPageRoute<void>(builder: (_) => const LinkedAccounts()))),
          if (ref.watch(storeProvider).user != null)
            CupertinoListTile(
                leading: const Icon(CupertinoIcons.lock_fill),
                title: Text(t(context, 'App lock (code)', 'قفل التطبيق برمز')),
                trailing: const CupertinoListTileChevron(),
                onTap: () => Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(
                    builder: (_) => PinSetup(ref.read(storeProvider).user!)))),
        ])),
        SliverToBoxAdapter(child: CupertinoListSection.insetGrouped(header: Text(t(context, 'More', 'المزيد')), children: [
          if (online && ref.watch(storeProvider).user != null)
            CupertinoListTile(
                title: Text(t(context, 'Send a complaint', 'إرسال شكوى أو اقتراح')), onTap: () => sendFeedback(context)),
          CupertinoListTile(
              leading: const Icon(CupertinoIcons.compass),
              title: Text(t(context, 'Explore and tools', 'استكشاف وأدوات')),
              trailing: const CupertinoListTileChevron(),
              onTap: () => Navigator.of(context, rootNavigator: true)
                  .push(CupertinoPageRoute<void>(builder: (_) => const Tools()))),
          CupertinoListTile(
              title: Text(t(context, 'Feed filters and muting', 'الفلاتر والكتم')),
              trailing: const CupertinoListTileChevron(),
              onTap: () => Navigator.of(context, rootNavigator: true)
                  .push(CupertinoPageRoute<void>(builder: (_) => const MutedWords()))),
          CupertinoListTile(
              title: Text(t(context, 'Daily streak', 'أيامك المتتالية')),
              trailing: Text('🔥 ${streak(ref.watch(storeProvider).days, DateTime.now())}')),
          if (ref.watch(storeProvider).user != null)
            CupertinoListTile(
                title: Text(t(context, 'My page', 'صفحتي')),
                trailing: const CupertinoListTileChevron(),
                onTap: () => Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(
                    builder: (_) => UserPage(ref.read(storeProvider).user!)))),
          for (final e in {
            t(context, 'My avatar', 'الأفاتار'): const AvatarMaker(),
            if (online && ref.watch(storeProvider).user != null) t(context, 'Change email', 'تغيير البريد الإلكتروني'): const ChangeEmail(),
            t(context, 'Blocked and muted', 'المحظورون والمكتومون'): const BlockedUsers(),
            t(context, 'Hidden posts', 'المنشورات المخفية'): const HiddenPosts(),
            t(context, 'Explore', 'استكشاف'): const Explore(),
            t(context, 'Community rules', 'قواعد المجتمع'): const InfoPage.rules(),
            t(context, 'Sticker store', 'متجر الملصقات'): const StickerStore(),
            t(context, 'Privacy', 'الخصوصية'): const InfoPage.privacy(),
            if (online && ref.watch(storeProvider).user != null) t(context, 'Inbox', 'الوارد'): const Inbox(),
            if (online && ref.watch(storeProvider).user != null)
              t(context, 'Removed posts and appeals', 'المزال والاستئناف'): const Moderation(),
          }.entries)
            CupertinoListTile(
                title: Text(e.key),
                trailing: const CupertinoListTileChevron(),
                onTap: () => Navigator.of(context, rootNavigator: true)
                    .push(CupertinoPageRoute<void>(builder: (_) => e.value))),
          row(t(context, 'Sounds', 'الأصوات'), soundProvider),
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
          CupertinoListTile(
              title: const Text('Ponds'),
              trailing: const CupertinoListTileChevron(),
              onTap: () => Navigator.of(context, rootNavigator: true)
                  .push(CupertinoPageRoute(builder: (_) => const Ponds()))),
          CupertinoListTile(
              title: Text(t(context, 'Bloop tour', 'جولة Bloop')),
              onTap: () => tour(context)),
          if (ref.watch(storeProvider).user != null) ...[
            if (online) CupertinoListTile(
                title: Text(t(context, 'Copy my data', 'نسخ بياناتي')),
                onTap: () => exportData(context)),
            if (online && !ref.watch(storeProvider).verified) CupertinoListTile(
                title: Text(t(context, 'Verify email', 'تأكيد الإيميل')),
                trailing: const CupertinoListTileChevron(),
                onTap: () => Navigator.of(context, rootNavigator: true)
                    .push(CupertinoPageRoute<void>(builder: (_) => VerifyEmail(ref.read(storeProvider))))),
            if (online) CupertinoListTile(
                title: Text(t(context, 'Account and safety', 'الحساب والأمان')),
                trailing: const CupertinoListTileChevron(),
                onTap: () => Navigator.of(context, rootNavigator: true)
                    .push(CupertinoPageRoute<void>(builder: (_) => AccountSafety(ref.read(storeProvider))))),
            if (online) CupertinoListTile(
                title: Text(t(context, 'Change password', 'تغيير كلمة المرور')),
                trailing: const CupertinoListTileChevron(),
                onTap: () => Navigator.of(context, rootNavigator: true)
                    .push(CupertinoPageRoute<void>(builder: (_) => const ChangePassword()))),
            if (online)
              CupertinoListTile(
                  title: Text(t(context, 'Accounts', 'الحسابات')),
                  trailing: const CupertinoListTileChevron(),
                  onTap: () => Navigator.of(context, rootNavigator: true)
                      .push(CupertinoPageRoute<void>(builder: (_) => Accounts(ref.read(storeProvider))))),
            CupertinoListTile(
                title: Text(t(context, 'Log out', 'تسجيل الخروج')),
                onTap: () => signOut(ref.read(storeProvider))),
            CupertinoListTile(
                title: Text(t(context, 'Two-factor sign-in', 'التحقق بخطوتين')),
                trailing: const CupertinoListTileChevron(),
                onTap: () => Navigator.of(context, rootNavigator: true)
                    .push(CupertinoPageRoute<void>(builder: (_) => const TwoFactorPage()))),
            CupertinoListTile(
                title: Text(t(context, 'Pause account', 'إيقاف الحساب مؤقتاً')),
                onTap: () => pauseAccount(context, ref.read(storeProvider))),
            CupertinoListTile(
                title: Text(t(context, 'Delete account', 'حذف الحساب'), style: const TextStyle(color: CupertinoColors.systemRed)),
                onTap: () => deleteAccount(context, ref.read(storeProvider))),
          ],
          if (ref.watch(storeProvider).admin) CupertinoListTile(
              title: const Text('Admin'),
              trailing: const CupertinoListTileChevron(),
              onTap: () => Navigator.of(context, rootNavigator: true)
                  .push(CupertinoPageRoute(builder: (_) => const AdminPage()))),
          CupertinoListTile(
              title: const Text('Bloop'),
              trailing: const CupertinoListTileChevron(),
              onTap: () => Navigator.of(context, rootNavigator: true)
                  .push(CupertinoPageRoute(builder: (_) => const Gallery()))),
          if (!online) CupertinoListTile(
              title: Text(t(context, 'Mod queue', 'طابور البلاغات')),
              trailing: const CupertinoListTileChevron(),
              onTap: () => Navigator.of(context, rootNavigator: true)
                  .push(CupertinoPageRoute(builder: (_) => const ModQueue()))),
        ])),
      ]),
    );
  }
}

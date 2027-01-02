// Renders the main screens to PNG files so layout can be reviewed without a device.
// Run: flutter test --update-goldens tool/shots_test.dart
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:glowpond/search_page.dart';
import 'package:glowpond/search_page.dart';
import 'package:glowpond/main.dart';
import 'package:glowpond/models.dart';
import 'package:glowpond/theme.dart';
import 'package:glowpond/account.dart';
import 'package:glowpond/avatar.dart';
import 'package:glowpond/chat.dart';
import 'package:glowpond/feed.dart';
import 'package:glowpond/gifts.dart';
import 'package:glowpond/library.dart';
import 'package:glowpond/me_hub.dart';
import 'package:glowpond/ponds.dart';
import 'package:glowpond/profile.dart';
import 'package:glowpond/sticker_store.dart';
import 'package:glowpond/tools.dart';
import 'package:glowpond/welcome.dart';


Future<void> fonts() async {
  final root = Platform.environment['FLUTTER_ROOT']!;
  Future<ByteData> read(String p) async => ByteData.sublistView(await File(p).readAsBytes());
  final latin = '$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf';
  final arabic = Directory('/usr/share/fonts').listSync(recursive: true).map((f) => f.path)
      .where((p) => p.contains('NotoNaskhArabic') || p.contains('NotoSansArabic') || p.contains('DejaVuSans.ttf'))
      .toList();
  final dejavu = arabic.where((p) => p.endsWith('DejaVuSans.ttf'));
  for (final family in ['Roboto', 'CupertinoSystemText', 'CupertinoSystemDisplay', '.SF Pro Text', '.SF Pro Display', 'Ahem', 'FlutterTest']) {
    final loader = FontLoader(family)..addFont(read(dejavu.isNotEmpty ? dejavu.first : latin));
    await loader.load();
  }
  final icons = FontLoader('packages/cupertino_icons/CupertinoIcons')
    ..addFont(rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'));
  await icons.load();
}

/// Sample feed for the home screenshot only; real users never see it.
List<Post> homeDemo() {
  Post p(String pond, String author, String text, int score, int age, int replies, int awards, [String? sticker]) =>
      Post(pond, author, text, score: score, age: age)
        ..commentCount = replies
        ..awards = awards
        ..sticker = sticker;
  return [
    p('cats', 'ليلى', 'قطتي قررت إن الكيبورد هو أحسن سرير في البيت', 342, 2, 48, 7),
    p('gaming', 'أحمد', 'خلصت اللعبة أخيراً بعد ٤٠ ساعة! إيه اللعبة اللي بعدها؟', 215, 4, 93, 3),
    p('food', 'سارة', 'كشري الساعة ٣ الفجر له طعم تاني خالص', 128, 6, 27, 2),
  ];
}

void main() {
  final pages = <String, Widget Function()>{
    'welcome': () => const Welcome(),
    'signup': () => const SignUp(),
    'home': () => const Shell(),
    'ponds': () => const Ponds(),
    'search': () => const Search(),
    'chats': () => const Chats(),
    'settings': () => const Settings(),
    'profile': () => const UserPage('mossy'),
    'other': () => const UserPage('luna'),
    'gifts': () => const GiftsPage('luna', own: false),
    'composer': () => const Composer(),
    'inbox': () => const MePage(),
    'pond': () => const PondPage('gaming'),
    'saved': () => const SavedPage(),
    'achievements': () => const AchievementsPage(),
    'avatar': () => const AvatarMaker(),
    'stickers': () => const StickerStore(),
    'tools': () => const Tools(),
  };
  // The app fetches its fonts at run time; let the test really download them.
  TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'), (_) async => Directory.systemTemp.path);
  setUpAll(() async {
    HttpOverrides.global = null;
    await fonts();
    // Ask for the theme fonts here, outside the fake clock of the tests.
    glowTheme(true, true);
    glowTheme(true, false);
    await GoogleFonts.pendingFonts();
  });
  for (final ar in [true, false]) {
    for (final entry in pages.entries) {
      final name = '${entry.key}_${ar ? 'ar' : 'en'}';
      testWidgets(name, (tester) async {
        tester.view.physicalSize = const Size(360 * 2, 740 * 2);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final problems = <String>[];
        final before = FlutterError.onError;
        FlutterError.onError = (d) => problems.add(d.exceptionAsString().split('\n').first);
        final store = Store()..user = 'mossy';
        if (entry.key == 'home') store.posts..clear()..addAll(homeDemo());
        await tester.pumpWidget(ProviderScope(
            overrides: [storeProvider.overrideWith((_) => store), arabicProvider.overrideWith((_) => ar)],
            child: CupertinoApp(
                debugShowCheckedModeBanner: false,
                theme: glowTheme(true, ar),
                locale: Locale(ar ? 'ar' : 'en'),
                supportedLocales: const [Locale('en'), Locale('ar')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                builder: (c, child) => compactUi(c, child!),
                home: entry.value())));
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(() async {
            await GoogleFonts.pendingFonts().catchError((_) => <void>[]);
            await Future<void>.delayed(const Duration(milliseconds: 300));
            for (final e in find.byType(Image).evaluate().toList()) {
              if (e.mounted) await precacheImage((e.widget as Image).image, e, onError: (_, __) {});
            }
          });
          await tester.pump(const Duration(milliseconds: 600));
        }
        await expectLater(find.byType(CupertinoApp), matchesGoldenFile('shots/$name.png'));
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 10));
        FlutterError.onError = before;
        tester.takeException();
        if (problems.isNotEmpty) File('tool/shots/problems.txt').writeAsStringSync('$name: ${problems.toSet().join(' | ')}\n', mode: FileMode.append);
      });
    }
  }
}

import 'package:flutter/services.dart';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

final darkProvider = StateProvider((_) => true);
final motionProvider = StateProvider((_) => true);
final arabicProvider = StateProvider((_) => false);
final bigTextProvider = StateProvider((_) => false);
final hapticsProvider = StateProvider((_) => true);
final compactProvider = StateProvider((_) => false);
final readingProvider = StateProvider((_) => false);

/// Vibration that the person can switch off in settings.
class Haptics {
  static bool on = true;
  static void selectionClick() {
    if (on) HapticFeedback.selectionClick();
  }

  static void lightImpact() {
    if (on) HapticFeedback.lightImpact();
  }

  static void mediumImpact() {
    if (on) HapticFeedback.mediumImpact();
  }
}
final dataSaverProvider = StateProvider((_) => false);

const navy = Color(0xFF0D1026), pink = Color(0xFFFF5DA2), teal = Color(0xFF2EF2C9),
    yellow = Color(0xFFFFD84D), violet = Color(0xFF8B6CFF);

String t(BuildContext c, String en, String ar) =>
    Localizations.localeOf(c).languageCode == 'ar' ? ar : en;

bool still(BuildContext c) =>
    MediaQuery.disableAnimationsOf(c) ||
    View.of(c).platformDispatcher.accessibilityFeatures.reduceMotion;

/// Colour themes: names, then background and accent for dark and for light.
const palettes = [
  (en: 'Pond', ar: 'البركة', dark: Color(0xFF0F1115), light: Color(0xFFF2F3F5), darkAccent: Color(0xFF6EA8FE), lightAccent: Color(0xFF2563EB)),
  (en: 'Lotus', ar: 'اللوتس', dark: Color(0xFF1E0F1F), light: Color(0xFFFFF4F9), darkAccent: pink, lightAccent: Color(0xFFB8185F)),
  (en: 'Sunset', ar: 'الغروب', dark: Color(0xFF1F130D), light: Color(0xFFFFF7EF), darkAccent: Color(0xFFFFA04D), lightAccent: Color(0xFFA34700)),
  (en: 'Lily', ar: 'ورق الزنبق', dark: Color(0xFF0C1A14), light: Color(0xFFF1FAF4), darkAccent: Color(0xFF6EE787), lightAccent: Color(0xFF176B38)),
];

CupertinoThemeData glowTheme(bool dark, bool arabic, [int theme = 0]) {
  final look = palettes[theme >= 0 && theme < palettes.length ? theme : 0];
  final ink = dark ? const Color(0xFFE8EAED) : const Color(0xFF17181C);
  final apple = defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
  var body = TextStyle(inherit: false, fontSize: 17, color: ink,
      fontFamily: 'CupertinoSystemText', textBaseline: TextBaseline.alphabetic);
  if (arabic) {
    body = GoogleFonts.cairo(textStyle: body);
  } else if (!apple) {
    body = GoogleFonts.inter(textStyle: body);
  }
  return CupertinoThemeData(
    brightness: dark ? Brightness.dark : Brightness.light,
    primaryColor: dark ? look.darkAccent : look.lightAccent,
    scaffoldBackgroundColor: dark ? look.dark : look.light,
    // Cards and bars sit one step above the background.
    barBackgroundColor: dark ? Color.alphaBlend(const Color(0x0FFFFFFF), look.dark) : const Color(0xFFFFFFFF),
    textTheme: CupertinoTextThemeData(
      textStyle: body,
      navTitleTextStyle: body.copyWith(fontWeight: FontWeight.w600),
      navLargeTitleTextStyle: body.copyWith(fontSize: 28, fontWeight: FontWeight.w800),
    ),
  );
}

class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.blur = true});
  final bool blur;
  final Widget child;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          enabled: blur,
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: ColoredBox(
            color: CupertinoTheme.of(context).barBackgroundColor,
            child: Padding(padding: const EdgeInsets.all(16), child: child),
          ),
        ),
      );
}

/// Ordinary posts belong to no community.
const profilePond = '~me';

String pondLabel(BuildContext c, String pond) => pond == profilePond ? t(c, 'Post', 'منشور عادي') : 'p/$pond';

/// One place that sets how compact the whole app is. Applied on top of the phone's own text size.
const uiTextScale = .9;

Widget compactUi(BuildContext context, Widget child, {bool bigger = false}) {
  final media = MediaQuery.of(context);
  return MediaQuery(
      data: media.copyWith(textScaler: TextScaler.linear(media.textScaler.scale(1) * uiTextScale * (bigger ? 1.2 : 1))),
      child: IconTheme.merge(data: const IconThemeData(size: 21), child: child));
}

/// A small red pill with a count of new things.
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});
  final int count;

  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: CupertinoColors.systemRed, borderRadius: BorderRadius.circular(10)),
      child: Text(count > 99 ? '99+' : '$count',
          textScaler: TextScaler.noScaling,
          style: const TextStyle(color: CupertinoColors.white, fontSize: 11, fontWeight: FontWeight.w800)));
}

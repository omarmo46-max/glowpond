import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:local_auth/local_auth.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'feed.dart';
import 'models.dart';
import 'motion.dart';
import 'theme.dart';

// ---- Links: glowpond://post/<id> opens the installed app. ----

String postLink(String id) => 'glowpond://post/$id';

String? postIdFromLink(Uri uri) {
  if (uri.scheme != 'glowpond' || uri.host != 'post' || uri.pathSegments.length != 1) return null;
  final id = uri.pathSegments.first;
  return RegExp(r'^[A-Za-z0-9-]{1,64}$').hasMatch(id) ? id : null;
}

Future<void> showPostQr(BuildContext context, String id) => showCupertinoDialog<void>(
    context: context,
    builder: (d) => CupertinoAlertDialog(
          title: Text(t(d, 'Scan to open', 'امسح لفتح المنشور')),
          content: Center(
              child: SizedBox(
                  width: 200,
                  height: 200,
                  child: QrImageView(data: postLink(id), backgroundColor: CupertinoColors.white))),
          actions: [CupertinoDialogAction(onPressed: () => Navigator.pop(d), child: Text(t(d, 'Close', 'إغلاق')))],
        ));

class DeepLinks extends ConsumerStatefulWidget {
  const DeepLinks({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<DeepLinks> createState() => _LinksState();
}

class _LinksState extends ConsumerState<DeepLinks> {
  StreamSubscription<Uri>? sub;

  @override
  void initState() {
    super.initState();
    try {
      sub = AppLinks().uriLinkStream.listen(open, onError: (Object e) => debugPrint('$e'));
    } catch (e) {
      debugPrint('$e');
    }
  }

  Future<void> open(Uri uri) async {
    final id = postIdFromLink(uri);
    if (id == null || !mounted || !online) return;
    await sync(context, () async {
      final post = await fetchPost(ref.read(storeProvider), id);
      if (mounted) await Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => PostPage(post)));
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// ---- Fingerprint or face, on top of the code. ----

Future<bool> biometricsAvailable() async {
  try {
    return (await LocalAuthentication().getAvailableBiometrics()).isNotEmpty;
  } catch (e) {
    debugPrint('$e');
    return false;
  }
}

class BiometricButton extends StatefulWidget {
  const BiometricButton({super.key, required this.onUnlocked});
  final VoidCallback onUnlocked;
  @override
  State<BiometricButton> createState() => _BioState();
}

class _BioState extends State<BiometricButton> {
  var available = false;

  @override
  void initState() {
    super.initState();
    biometricsAvailable().then((v) {
      if (mounted) setState(() => available = v);
    });
  }

  Future<void> ask() async {
    try {
      final ok = await LocalAuthentication().authenticate(
          localizedReason: t(context, 'Unlock Glowpond', 'افتح Glowpond'),
          options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true));
      if (ok && mounted) widget.onUnlocked();
    } on PlatformException catch (e) {
      debugPrint('$e'); // The code still works.
    }
  }

  @override
  Widget build(BuildContext context) => available
      ? CupertinoButton(onPressed: ask, child: Text(t(context, 'Use fingerprint or face', 'افتح بالبصمة أو الوجه')))
      : const SizedBox.shrink();
}

// ---- Location in chat: approximate, one time, sent only after confirming. ----

final _place = RegExp(r'^\[loc:(-?\d{1,2}\.\d{1,3}),(-?\d{1,3}\.\d{1,3})\]$');

({double lat, double lng})? parsePlace(String text) {
  final m = _place.firstMatch(text);
  if (m == null) return null;
  final lat = double.parse(m[1]!), lng = double.parse(m[2]!);
  return lat.abs() <= 90 && lng.abs() <= 180 ? (lat: lat, lng: lng) : null;
}

/// Three decimals is about 100 metres.
String placeMessage(double lat, double lng) => '[loc:${lat.toStringAsFixed(3)},${lng.toStringAsFixed(3)}]';

/// Returns the message to send, or null when the person cancels.
Future<String?> pickPlace(BuildContext context) async {
  final yes = await showCupertinoDialog<bool>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
            title: Text(t(d, 'Send your location?', 'هل تريد إرسال موقعك؟')),
            content: Text(t(d, 'Only send it to people you know and trust.', 'أرسله فقط لمن تعرفهم وتثق بهم.')),
            actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(t(d, 'Cancel', 'إلغاء'))),
              CupertinoDialogAction(onPressed: () => Navigator.pop(d, true), child: Text(t(d, 'Send', 'إرسال'))),
            ],
          ));
  if (yes != true) return null;
  var allowed = await Geolocator.checkPermission();
  if (allowed == LocationPermission.denied) allowed = await Geolocator.requestPermission();
  if (allowed == LocationPermission.denied || allowed == LocationPermission.deniedForever) {
    throw Exception('Location permission is off');
  }
  final at = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 20)));
  return placeMessage(at.latitude, at.longitude);
}

class PlaceBubble extends StatelessWidget {
  const PlaceBubble(this.lat, this.lng, {super.key});
  final double lat, lng;

  @override
  Widget build(BuildContext context) => CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: () => launchUrl(Uri.parse('https://www.openstreetmap.org/?mlat=$lat&mlon=$lng#map=15/$lat/$lng'),
            mode: LaunchMode.externalApplication),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(CupertinoIcons.location_solid),
          const SizedBox(width: 6),
          Flexible(child: Text(t(context, 'Approximate location (open map)', 'موقع تقريبي (افتح الخريطة)'))),
        ]),
      );
}

Future<void> copyPostLink(BuildContext context, String id) async {
  await Clipboard.setData(ClipboardData(text: postLink(id)));
  if (context.mounted) toast(context, t(context, 'Link copied.', 'تم نسخ الرابط.'));
}

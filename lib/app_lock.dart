import 'package:flutter/cupertino.dart';
import 'device.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api.dart';
import 'bloop.dart';
import 'models.dart';
import 'theme.dart';

const _vault = FlutterSecureStorage();

/// Changes whenever a code is set or removed, so the lock reloads it.
final pinVersion = ValueNotifier(0);

/// Seconds to wait after [fails] wrong tries: none for four, then growing.
int lockDelay(int fails) => fails < 5 ? 0 : (30 * (fails - 4)).clamp(30, 300);

/// A four digit pad. Used above the navigator, so it needs no text field.
class PinPad extends StatefulWidget {
  const PinPad({super.key, required this.title, required this.onPin, this.footer});
  final String title;
  /// Returns an error to show, or null when the code was accepted.
  final Future<String?> Function(String pin) onPin;
  final Widget? footer;
  @override
  State<PinPad> createState() => _PadState();
}

class _PadState extends State<PinPad> {
  var pin = '';
  String? error;
  var busy = false;

  Future<void> press(String digit) async {
    if (busy || pin.length >= 4) return;
    HapticFeedback.selectionClick();
    setState(() {
      pin += digit;
      error = null;
    });
    if (pin.length < 4) return;
    busy = true;
    final problem = await widget.onPin(pin);
    busy = false;
    if (mounted) {
      setState(() {
        pin = '';
        error = problem;
      });
    }
  }

  Widget key(String d) => SizedBox(
      width: 84, height: 64,
      child: CupertinoButton(onPressed: () => press(d), child: Text(d, style: const TextStyle(fontSize: 30))));

  @override
  Widget build(BuildContext context) => SafeArea(child: Center(child: SingleChildScrollView(child: Column(children: [
        const Bloop(mood: Mood.wink, size: 110),
        Text(widget.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Text(List.generate(4, (i) => i < pin.length ? '●' : '○').join('  '),
            style: const TextStyle(fontSize: 24, color: pink)),
        SizedBox(height: 28, child: Text(error ?? '', style: const TextStyle(color: CupertinoColors.destructiveRed))),
        // Digits keep their order in Arabic too.
        Directionality(textDirection: TextDirection.ltr, child: Column(children: [
          for (final row in const ['123', '456', '789'])
            Row(mainAxisSize: MainAxisSize.min, children: [for (final d in row.split('')) key(d)]),
          Row(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(width: 84),
            key('0'),
            SizedBox(width: 84, child: CupertinoButton(
                onPressed: () => setState(() => pin = pin.isEmpty ? '' : pin.substring(0, pin.length - 1)),
                child: Icon(CupertinoIcons.delete_left, semanticLabel: t(context, 'Delete', 'حذف')))),
          ]),
        ])),
        if (widget.footer != null) widget.footer!,
      ]))));
}

/// Covers the app until the code is typed: on start and after leaving the app.
class AppLock extends ConsumerStatefulWidget {
  const AppLock({super.key, required this.user, required this.child});
  final String? user;
  final Widget child;
  @override
  ConsumerState<AppLock> createState() => _LockState();
}

class _LockState extends ConsumerState<AppLock> with WidgetsBindingObserver {
  String? pin;
  var locked = false, loading = false, fails = 0;
  DateTime? until;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    pinVersion.addListener(reload);
    load(lock: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pinVersion.removeListener(reload);
    super.dispose();
  }

  void reload() => load(lock: false);

  @override
  void didUpdateWidget(AppLock old) {
    super.didUpdateWidget(old);
    if (old.user != widget.user) load(lock: true);
  }

  Future<void> load({required bool lock}) async {
    final user = widget.user;
    String? saved;
    var tries = 0;
    DateTime? wait;
    if (user != null) {
      if (lock) loading = true;
      try {
        saved = await _vault.read(key: 'pin_$user');
        // Wrong tries survive a restart, so closing the app does not skip the wait.
        final parts = (await _vault.read(key: 'pinfails_$user'))?.split('|');
        if (parts != null && parts.length == 2) {
          tries = int.tryParse(parts[0]) ?? 0;
          wait = DateTime.tryParse(parts[1]);
        }
      } catch (e) {
        debugPrint('$e');
      }
    }
    if (!mounted || user != widget.user) return;
    setState(() {
      pin = saved;
      loading = false;
      locked = lock && saved != null;
      fails = tries;
      until = wait;
    });
  }

  Future<void> remember() async {
    try {
      await _vault.write(key: 'pinfails_${widget.user}', value: fails == 0 ? null : '$fails|${until?.toIso8601String()}');
    } catch (e) {
      debugPrint('$e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && pin != null) setState(() => locked = true);
  }

  Future<String?> check(String typed) async {
    final wait = until?.difference(DateTime.now()).inSeconds ?? 0;
    if (wait > 0) return t(context, 'Wait $wait seconds', 'انتظر $wait ثانية');
    if (typed == pin) {
      setState(() {
        locked = false;
        fails = 0;
        until = null;
      });
      await remember();
      return null;
    }
    fails++;
    until = DateTime.now().add(Duration(seconds: lockDelay(fails)));
    await remember();
    if (!mounted) return null;
    return t(context, 'Wrong code', 'رمز خاطئ');
  }

  @override
  Widget build(BuildContext context) {
    final hidden = locked || loading;
    return Stack(fit: StackFit.expand, children: [
      // Hidden content is also out of reach of screen readers and the keyboard.
      ExcludeSemantics(excluding: hidden, child: ExcludeFocus(excluding: hidden, child: widget.child)),
      if (hidden)
        ColoredBox(
          color: navy,
          child: loading
              ? const Center(child: CupertinoActivityIndicator())
              : CupertinoTheme(
                  data: CupertinoTheme.of(context).copyWith(brightness: Brightness.dark),
                  child: DefaultTextStyle(
                    style: const TextStyle(color: CupertinoColors.white),
                    child: PinPad(
                      title: t(context, 'Enter your code', 'أدخل رمزك'),
                      onPin: check,
                      footer: Column(mainAxisSize: MainAxisSize.min, children: [
                        BiometricButton(
                            onUnlocked: () {
                              setState(() {
                                locked = false;
                                fails = 0;
                                until = null;
                              });
                              remember();
                            }),
                        CupertinoButton(
                        onPressed: () async {
                          // Forgetting the code means signing in again.
                          final user = widget.user;
                          try {
                            await _vault.delete(key: 'pin_$user');
                            await _vault.delete(key: 'pinfails_$user');
                          } catch (e) {
                            debugPrint('$e');
                          }
                          await signOut(ref.read(storeProvider));
                        },
                        child: Text(t(context, 'Forgot? Sign out', 'نسيت؟ تسجيل الخروج')),
                      ),
                      ]),
                    ),
                  ),
                ),
        ),
    ]);
  }
}

/// Settings page: set a new code (typed twice) or remove it.
class PinSetup extends StatefulWidget {
  const PinSetup(this.user, {super.key});
  final String user;
  @override
  State<PinSetup> createState() => _SetupState();
}

class _SetupState extends State<PinSetup> {
  String? first;

  Future<void> store(String? value) async {
    await _vault.write(key: 'pin_${widget.user}', value: value);
    pinVersion.value++;
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'App lock', 'قفل التطبيق'))),
        child: PinPad(
          title: first == null ? t(context, 'New code', 'رمز جديد') : t(context, 'Type it again', 'أعد كتابته'),
          onPin: (typed) async {
            if (first == null) {
              setState(() => first = typed);
              return null;
            }
            if (typed != first) {
              setState(() => first = null);
              return t(context, 'Codes differ', 'الرمزان مختلفان');
            }
            try {
              await store(typed);
              return null;
            } catch (e) {
              debugPrint('$e');
              return context.mounted ? t(context, 'Could not save', 'تعذر الحفظ') : null;
            }
          },
          footer: CupertinoButton(
              onPressed: () => store(null),
              child: Text(t(context, 'Turn the lock off', 'إيقاف القفل'))),
        ),
      );
}

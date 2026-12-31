import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'bloop.dart';
import 'models.dart';
import 'motion.dart';
import 'theme.dart';

/// Shown once after sign-in to people who have not joined any pond yet.
class Interests extends ConsumerStatefulWidget {
  const Interests({super.key});
  @override
  ConsumerState<Interests> createState() => _InterestsState();
}

class _InterestsState extends ConsumerState<Interests> {
  final chosen = <String>{};
  var busy = false;

  Future<void> done() async {
    final s = ref.read(storeProvider);
    setState(() => busy = true);
    try {
      for (final pond in chosen) {
        if (s.joined.contains(pond)) continue;
        if (online) await api('ponds/$pond/join', {});
        s.change(() => s.joined.add(pond));
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('$e');
      if (mounted) {
        setState(() => busy = false);
        toast(context, t(context, 'Could not join. Try again.', 'تعذر الانضمام. حاول مرة أخرى.'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ponds = ref.watch(storeProvider).ponds.keys.toList();
    // Three picks, or every pond when there are fewer than three.
    final need = ponds.length < 3 ? ponds.length : 3;
    return CupertinoPageScaffold(
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(24), children: [
        const Center(child: Bloop(mood: Mood.wink)),
        Text(t(context, 'What do you love?', 'ماذا تحب؟'),
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
        Text(t(context, 'Pick $need ponds or more.', 'اختر $need برك أو أكثر.'), textAlign: TextAlign.center),
        const SizedBox(height: 20),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          for (final pond in ponds)
            AnimatedScale(
              scale: chosen.contains(pond) && !still(context) ? 1.08 : 1,
              duration: const Duration(milliseconds: 350),
              curve: Curves.elasticOut,
              child: CupertinoButton(
                  color: violet.withValues(alpha: chosen.contains(pond) ? .8 : .2),
                  borderRadius: BorderRadius.circular(30),
                  onPressed: () => setState(() => chosen.contains(pond) ? chosen.remove(pond) : chosen.add(pond)),
                  child: Text('p/$pond', style: const TextStyle(color: CupertinoColors.white))),
            ),
        ]),
        const SizedBox(height: 24),
        CupertinoButton.filled(
            onPressed: busy || chosen.length < need ? null : done,
            child: busy ? const CupertinoActivityIndicator() : Text(t(context, 'Dive in', 'اغطس'))),
        CupertinoButton(onPressed: busy ? null : () => Navigator.pop(context), child: Text(t(context, 'Skip', 'تخطي'))),
      ])),
    );
  }
}

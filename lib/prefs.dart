import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'models.dart';
import 'words.dart';
import 'sounds.dart';
import 'theme.dart';

const _vault = FlutterSecureStorage();

/// Brings back theme, motion, language and sound choices, then saves every change.
Future<void> keepSettings(ProviderContainer box) async {
  final all = {'dark': darkProvider, 'motion': motionProvider, 'arabic': arabicProvider, 'sound': soundProvider, 'bigText': bigTextProvider, 'saver': dataSaverProvider, 'haptics': hapticsProvider, 'compact': compactProvider, 'reading': readingProvider};
  // Favorite and recent stickers.
  final store = box.read(storeProvider);
  final written = <String, String>{};
  final lists = <String, Iterable<String>>{'favs': store.favs, 'recent': store.recent, 'muted': store.muted, 'days': store.days, 'mutedPonds': store.mutedPonds, 'searches': store.searches, 'recentSearches': store.recentSearches, 'replies': store.replies, 'read': store.read, 'flags': store.flags};
  try {
    for (final key in lists.keys) {
      final saved = await _vault.read(key: 'set_$key');
      if (saved == null || saved.isEmpty) continue;
      written[key] = saved;
      final target = lists[key]!;
      if (target is Set<String>) {
        target.addAll(saved.split(','));
      } else {
        store.recent.addAll(saved.split(','));
      }
    }
  } catch (e) {
    debugPrint('$e');
  }
  box.listen(storeProvider, (_, __) async {
    // Today counts for the streak; only the last 400 days are kept.
  Future<void>.microtask(() => store.change(() {
        store.days.add(dayKey(DateTime.now()));
        while (store.days.length > 400) {
          store.days.remove(store.days.reduce((a, b) => a.compareTo(b) < 0 ? a : b));
        }
      }));
  for (final MapEntry(:key, :value) in lists.entries) {
      final now = value.join(',');
      if (written[key] == now) continue;
      written[key] = now;
      try {
        await _vault.write(key: 'set_$key', value: now);
      } catch (e) {
        debugPrint('$e');
      }
    }
  });
  for (final MapEntry(key: name, value: setting) in all.entries) {
    try {
      final saved = await _vault.read(key: 'set_$name');
      if (saved != null) box.read(setting.notifier).state = saved == '1';
    } catch (e) {
      debugPrint('$e');
    }
    box.listen<bool>(setting, (_, on) async {
      try {
        await _vault.write(key: 'set_$name', value: on ? '1' : '0');
      } catch (e) {
        debugPrint('$e');
      }
    });
  }
}

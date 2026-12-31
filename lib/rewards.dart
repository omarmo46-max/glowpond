/// Stickers that open after a run of days: sticker name to days needed.
const rewards = {'bloop_cool': 3, 'bloop_dance': 7, 'bloop_glow': 14};

/// The best run of days in a row ever reached, so a reward is never taken back.
int bestStreak(Set<String> days) {
  final list = [for (final d in days) DateTime.parse('${d}T12:00:00Z')]..sort();
  var best = 0, run = 0;
  DateTime? last;
  for (final day in list) {
    run = last != null && day.difference(last).inDays == 1 ? run + 1 : 1;
    if (run > best) best = run;
    last = day;
  }
  return best;
}

bool unlocked(String sticker, Set<String> days) => bestStreak(days) >= (rewards[sticker] ?? 0);

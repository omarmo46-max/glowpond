/// One inbox line per kind, naming the latest people. Input is newest first.
List<(String kind, List<String> actors)> groupNotices(List notices) {
  final groups = <String, List<String>>{};
  for (final n in notices) {
    groups.putIfAbsent('${n['kind']}', () => []).add('${n['actor']}');
  }
  // Moderators first; the rest stay newest first.
  return [
    if (groups['mod'] case final mods?) ('mod', mods),
    for (final e in groups.entries)
      if (e.key != 'mod') (e.key, e.value)
  ];
}

String actorsLine(List<String> actors) {
  final names = actors.toSet().toList();
  final shown = names.take(2).join('، ');
  return names.length > 2 ? '$shown +${names.length - 2}' : shown;
}

int _distance(String a, String b) {
  var row = List.generate(b.length + 1, (i) => i);
  for (var i = 0; i < a.length; i++) {
    final next = [i + 1];
    for (var j = 0; j < b.length; j++) {
      final swap = row[j] + (a[i] == b[j] ? 0 : 1);
      final edit = next[j] < row[j + 1] ? next[j] + 1 : row[j + 1] + 1;
      next.add(swap < edit ? swap : edit);
    }
    row = next;
  }
  return row.last;
}

/// The closest known word when [typed] looks like a slip, otherwise null.
String? didYouMean(String typed, Iterable<String> words) {
  if (typed.length < 3 || words.contains(typed)) return null;
  String? best;
  var score = typed.length > 5 ? 3 : 2;
  for (final w in words) {
    final d = _distance(typed, w);
    if (d < score && !w.startsWith(typed)) {
      best = w;
      score = d;
    }
  }
  return best;
}

/// Puts one fresh, little-voted post after every four, so new authors get seen.
List<T> giveNewAChance<T>(List<T> posts, bool Function(T) isFresh) {
  final fresh = posts.where(isFresh).toList(), rest = posts.where((p) => !isFresh(p)).toList();
  final out = <T>[];
  var f = 0;
  for (var i = 0; i < rest.length; i++) {
    out.add(rest[i]);
    if (i % 4 == 3 && f < fresh.length) out.add(fresh[f++]);
  }
  return out..addAll(fresh.skip(f));
}

/// Avoids two posts of the same type in a row when a different one is close behind.
List<T> spreadTypes<T>(List<T> posts, String Function(T) type) {
  final left = [...posts], out = <T>[];
  while (left.isNotEmpty) {
    var i = out.isEmpty ? 0 : left.indexWhere((p) => type(p) != type(out.last));
    // Look only a few places ahead, so the chosen order still matters.
    if (i < 0 || i > 4) i = 0;
    out.add(left.removeAt(i));
  }
  return out;
}

/// Notices grouped by the post they lead to, then by kind. Newest post first,
/// with moderator replies ahead of everything.
List<(String? postId, String kind, List<String> actors)> groupByPost(List notices) {
  final posts = <String?, List>{};
  for (final n in notices) {
    posts.putIfAbsent(n['postId'] as String?, () => []).add(n);
  }
  final all = [
    for (final e in posts.entries)
      for (final (kind, actors) in groupNotices(e.value)) (e.key, kind, actors)
  ];
  return [...all.where((g) => g.$2 == 'mod'), ...all.where((g) => g.$2 != 'mod')];
}

import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum Fx { rainbow, neon, shine, sparkle, wave, fire, ice, glitch, shake, typewriter, gradient, spoiler }

class Span {
  Span(this.start, this.end, this.fx);
  final int start, end;
  final Fx fx;
}

/// Keeps effects in place while typing; drops the ones that were edited.
List<Span> shiftSpans(String old, String now, List<Span> spans) {
  var a = 0;
  while (a < old.length && a < now.length && old[a] == now[a]) {
    a++;
  }
  var b = old.length, c = now.length;
  while (b > a && c > a && old[b - 1] == now[c - 1]) {
    b--;
    c--;
  }
  return [
    for (final s in spans)
      if (s.end <= a) s else if (s.start >= b) Span(s.start + c - b, s.end + c - b, s.fx)
  ];
}

/// Adds an effect, replacing any it overlaps. Arabic grows to whole words so
/// letters stay joined. Returns null when the limit is reached.
List<Span>? addSpan(List<Span> spans, String text, int start, int end, Fx fx, int max) {
  if (RegExp(r'[\u0600-\u06FF]').hasMatch(text.substring(start, end))) {
    final space = RegExp(r'\s');
    while (start > 0 && !space.hasMatch(text[start - 1])) {
      start--;
    }
    while (end < text.length && !space.hasMatch(text[end])) {
      end++;
    }
  }
  final kept = spans.where((s) => s.end <= start || s.start >= end).toList();
  return kept.length >= max ? null : [...kept, Span(start, end, fx)];
}

class Comment {
  Comment(this.author, this.text, [this.fx = const []]);
  final String author;
  String text;
  List<Span> fx;
  bool edited = false, scoreHidden = false, convincedMe = false;
  int convinced = 0;
  int score = 0, vote = 0;
  String? userFlair;
  Fx? nameFx;
  int frame = 0;
  DateTime at = DateTime.now();
  int get total => score + vote;
  String? sticker, id, photo, video, image;
  bool deleted = false, isMod = false;
  var avatar = <int>[];
  final replies = <Comment>[];
}

class Post {
  Post(this.pond, this.author, this.text, {this.fx = const [], this.score = 1, this.age = 0});
  final String pond, author;
  bool locked = false, pinned = false;
  String? best; // id of the reply the author chose
  String? outcome; // what happened later
  String? commentMode; // null, 'qa' or 'contest'
  String text;
  List<Span> fx;
  bool edited = false;
  final int score, age; // age in hours
  int vote = 0;
  bool saved = false, awarded = false, ai = false;
  String? video, image, link, flair, photo;
  var avatar = <int>[];
  var images = <String>[], poll = <String>[];
  var counts = <int>[];
  int? choice;
  int awards = 0;
  String? userFlair;
  Fx? nameFx;
  int frame = 0;
  String? removed;
  String? sticker, id;
  final comments = <Comment>[];
  int commentCount = 0;
  DateTime? at, pollEndsAt;
  bool pollSealed = false; // results are withheld until the poll closes
  bool scoreHidden = false, flagged = false, pollMulti = false;
  int voters = 0;
  final picking = <int>{}; // marked but not yet sent, in a multiple-choice poll
  String series = '';
  bool shared = false; // a repost
  String? coauthor;
  Map? original; // the reposted post, null once it is gone
  var pollImages = <String>[];
  var alts = <String>[]; // image descriptions, in display order
  String altAt(int i) => i < alts.length ? alts[i] : '';
  int get total => score + vote;
  // A hidden score ranks as neutral; a much reported post ranks much lower.
  double get weight => scoreHidden ? 1 : (flagged && total > 0 ? total * .2 : total.toDouble());
  // Rising favours speed in the first day; Hot counts votes on a log scale, so early
  // votes matter most and a post halves its rank about every 12 hours.
  double get rising => age < 24 ? weight / pow(age + 2, 1.5) : -1;
  double get hot => weight.sign * log(1 + weight.abs()) / ln2 - age / 12;
}

class Store extends ChangeNotifier {
  static const demo = String.fromEnvironment('API_URL') == '';
  bool loading = !demo, failed = false, admin = false, loadingMore = false;
  bool verified = true; // false only when the server says so
  /// Date of the oldest post of the last feed page; null when there are no more.
  String? cursor;
  final followedPosts = <String>{};
  final moreChoices = <String, List<int>>{};
  int get colorTheme => int.tryParse(flags.firstWhere((f) => f.startsWith('theme:'), orElse: () => 'theme:0').substring(6)) ?? 0;
  set colorTheme(int v) => flags
    ..removeWhere((f) => f.startsWith('theme:'))
    ..add('theme:$v');
  String? user, photo;
  Fx? nameFx;
  int frame = 0, glow = 0;
  var avatar = <int>[];
  final hidden = <Post>{}; // demo posts have no id
  final hiddenIds = <String>{};
  final blocked = <String>{};
  final following = <String>{};
  final reports = <Post, String>{};
  final notes = <String>[];
  Iterable<Post> get visible => posts.where(
      (p) => p.removed == null && !hidden.contains(p) && !hiddenIds.contains(p.id) && !blocked.contains(p.author) && !isMuted(p.text));
  var ponds = <String, String>{for (final p in ['gaming', 'food', 'cats', 'anime', 'music', 'tech']) p: ''};
  final favs = <String>{};
  final muted = <String>{}; // words
  final mutedPonds = <String>{};
  final searches = <String>{}; // saved search words
  final recentSearches = <String>{}; // newest last
  final replies = <String>{}; // quick replies
  String get tapSound => flags.contains('tap:bloop') ? 'bloop' : 'drop';
  final read = <String>{}; // ids of opened posts
  final flags = <String>{}; // 'hideRead', 'sort:N'
  int get feedSort => int.tryParse(flags.firstWhere((f) => f.startsWith('sort:'), orElse: () => 'sort:0').substring(5)) ?? 0;
  set feedSort(int v) => flags
    ..removeWhere((f) => f.startsWith('sort:'))
    ..add('sort:$v');
  bool showInFeed(Post p) =>
      !mutedPonds.contains(p.pond) && !(flags.contains('hideRead') && read.contains(p.id));
  final days = <String>{}; // days the app was opened
  bool isMuted(String text) {
    final lower = text.toLowerCase();
    return muted.any(lower.contains);
  }
  final recent = <String>[];
  var bots = <String>{};
  bool offline = false; // the last load never reached the server
  final joined = <String>{'gaming'};
  final posts = <Post>[
    if (demo) ...[
    Post('gaming', 'mossy', 'What game got you through a rough week?',
        fx: [Span(5, 9, Fx.rainbow)], score: 128, age: 5)
      ..comments.add(Comment('ribbit', 'A cozy farming one, every time.')
        ..replies.add(Comment('mossy', 'Great pick.'))),
    Post('food', 'taco_newt', 'Hot take: cold pizza is breakfast.',
        fx: [Span(10, 20, Fx.fire)], score: 64, age: 1),
    Post('cats', 'luna', 'قطتي ليلى نامت على لوحة المفاتيح مرة أخرى',
        fx: [Span(10, 14, Fx.wave)], score: 210, age: 30),
    ],
  ];
  void change(VoidCallback f) {
    f();
    notifyListeners();
  }
}

final storeProvider = ChangeNotifierProvider((_) => Store());

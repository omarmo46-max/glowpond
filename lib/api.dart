import 'account.dart';
import 'dart:async';
import 'dart:typed_data';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'models.dart';
import 'theme.dart';

/// Empty API_URL means demo mode with local data only.
const apiUrl = String.fromEnvironment('API_URL');
const online = apiUrl != '';
const _vault = FlutterSecureStorage();

/// Lets the UI drop the user when the token expires.
VoidCallback? onExpired;

/// Username to token, for switching between accounts on this device.
Future<Map<String, String>> savedAccounts() async {
  try {
    return Map<String, String>.from(jsonDecode(await _vault.read(key: 'accounts') ?? '{}'));
  } catch (_) {
    return {};
  }
}

Future<void> _saveAccounts(Map<String, String> all) => _vault.write(key: 'accounts', value: jsonEncode(all));

/// Switches to a remembered account, or to the sign-in screen when [name] is null.
Future<void> switchAccount(Store s, String? name) async {
  final token = name == null ? null : (await savedAccounts())[name];
  _clear(s);
  if (token == null) {
    await _vault.delete(key: 'token');
    return;
  }
  await _vault.write(key: 'token', value: token);
  await reload(s);
  // An expired token leaves nobody signed in; forget it.
  if (s.user == null) await _saveAccounts((await savedAccounts())..remove(name));
}

Future<void> signOut(Store s) async {
  if (online) {
    await _vault.delete(key: 'token');
    if (s.user != null) await _saveAccounts((await savedAccounts())..remove(s.user));
  }
  _clear(s);
}

void _clear(Store s) {
  s.change(() {
    s.user = null;
    s.admin = false;
    s.verified = true;
    s.avatar = [];
    s.photo = null;
    s.nameFx = null;
    s.frame = 0;
    s.glow = 0;
    s.joined.clear();
    s.following.clear();
    s.blocked.clear();
    s.hidden.clear();
    s.hiddenIds.clear();
    s.followedPosts.clear();
    s.moreChoices.clear();
  });
}

class ApiError implements Exception {
  ApiError(this.status, this.message);
  final int status;
  final String message;
  @override
  String toString() => message.isEmpty ? 'Error $status' : message;
}

/// What a person should read: no class names, and Arabic for the common cases.
String errorText(BuildContext c, Object e) {
  if (e is ApiError) {
    if (e.status == 429) return t(c, 'Too many attempts. Wait a minute and try again.', 'محاولات كثيرة. انتظر دقيقة ثم حاول مرة أخرى.');
    if (e.status >= 500) return t(c, 'Something went wrong on our side. Try again.', 'حدث خطأ لدينا. حاول مرة أخرى.');
    final arabic = Localizations.localeOf(c).languageCode == 'ar';
    if (!arabic && e.message.isNotEmpty) return e.message;
    return switch (e.status) {
      401 => t(c, 'Please sign in again.', 'سجّل الدخول من جديد.'),
      403 => t(c, 'You are not allowed to do that.', 'غير مسموح لك بهذا الإجراء.'),
      404 => t(c, 'This is no longer available.', 'لم يعد هذا المحتوى متاحاً.'),
      409 => t(c, 'That is already taken.', 'هذا مستخدَم من قبل.'),
      _ => t(c, 'Check what you entered and try again.', 'راجع البيانات وحاول مرة أخرى.'),
    };
  }
  if (e is TimeoutException || e is http.ClientException) {
    return t(c, 'No connection. Check the internet and try again.', 'لا يوجد اتصال. تحقق من الإنترنت وحاول مرة أخرى.');
  }
  return '$e'.replaceFirst('Exception: ', '');
}

Future<dynamic> api(String path, [Object? body]) async {
  final token = await _vault.read(key: 'token');
  final headers = {'content-type': 'application/json', 'x-device': kIsWeb ? 'web' : defaultTargetPlatform.name, if (token != null) 'authorization': 'Bearer $token'};
  final url = Uri.parse('$apiUrl/$path');
  final r = await (body == null
          ? http.get(url, headers: headers)
          : http.post(url, headers: headers, body: jsonEncode(body)))
      .timeout(const Duration(seconds: 10));
  if (r.statusCode == 401 && !path.startsWith('auth') && path != 'account/delete' && path != 'account/pause' && path != 'account/password') {
    await _vault.delete(key: 'token');
    onExpired?.call();
  }
  dynamic data;
  try {
    data = r.body.isEmpty ? null : jsonDecode(r.body);
  } on FormatException {
    // A proxy error page is not JSON.
    throw ApiError(r.statusCode >= 400 ? r.statusCode : 502, '');
  }
  if (r.statusCode >= 400) throw ApiError(r.statusCode, data is Map ? '${data['message']}' : '');
  return data;
}

Future<void> sync(BuildContext context, Future<void> Function() job) async {
  if (!online) return;
  try {
    await job();
  } catch (e) {
    if (!context.mounted) return;
    await showCupertinoDialog<void>(
        context: context,
        builder: (c) => CupertinoAlertDialog(content: Text(errorText(context, e)), actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(c), child: Text(t(context, 'OK', 'حسناً')))
            ]));
  }
}

Fx? _fx(String? name) => name == null ? null : Fx.values.asNameMap()[name];

List<Span> _spans(List? list) =>
    [for (final e in list ?? []) Span(e['start'], e['end'], Fx.values.byName(e['fx']))];

List<Map<String, Object>> spansJson(List<Span> s) =>
    [for (final e in s) {'start': e.start, 'end': e.end, 'fx': e.fx.name}];

/// Loads everything and records whether it worked, so the feed can say so.
/// Things kept on this device are filed under the username, so a rename moves them.
Future<void> renameLocal(String from, String to) async {
  if (from == to) return;
  try {
    for (final e in (await _vault.readAll()).entries) {
      String? next;
      for (final prefix in const ['pin_', 'pinfails_', 'drafts_', 'saved_', 'savedposts_']) {
        if (e.key == '$prefix$from') next = '$prefix$to';
      }
      if (e.key.startsWith('pinned_${from}_')) next = 'pinned_${to}_${e.key.substring('pinned_${from}_'.length)}';
      if (next == null) continue;
      await _vault.write(key: next, value: e.value);
      await _vault.delete(key: e.key);
    }
    final all = await savedAccounts();
    final token = all.remove(from);
    if (token != null) await _saveAccounts(all..[to] = token);
  } catch (e) {
    debugPrint('$e');
  }
}

/// Keeps an active person signed in instead of expiring them after a week.
Future<void> refreshSession(Store s) async {
  try {
    final token = (await api('me/refresh', {}))['token'] as String;
    await _vault.write(key: 'token', value: token);
    final all = await savedAccounts();
    if (s.user != null && all.containsKey(s.user)) await _saveAccounts(all..[s.user!] = token);
  } catch (_) {
    // Offline: the current token still works until it expires.
  }
}

Future<void> reload(Store s, {bool keep = false}) async {
  try {
    await loadAll(s, keep: keep);
    s.failed = false;
  } catch (e) {
    debugPrint('$e');
    s.failed = true;
    s.offline = RegExp('SocketException|ClientException|TimeoutException').hasMatch('$e');
  }
  s.change(() => s.loading = false);
}

/// After a refresh, keeps the older pages and loaded comments so the list does not jump.
List<Post> mergeRefresh(List<Post> old, List<Post> fresh, {required bool morePages}) {
  final byId = {for (final p in old) if (p.id != null) p.id!: p};
  for (final p in fresh) {
    p.comments.addAll(byId[p.id]?.comments ?? const []);
  }
  if (!morePages) return fresh;
  final times = [for (final p in fresh) if (p.at != null) p.at!]..sort();
  if (times.isEmpty) return fresh;
  return [...fresh, for (final p in old) if (p.at != null && p.at!.isBefore(times.first)) p];
}

Future<void> loadAll(Store s, {bool keep = false}) async {
  if (!online) return;
  var mine = <String, int>{};
  String? user;
  var admin = false, verified = true;
  var joined = <String>[];
  var follows = <String>[];
  var blocked = <String>[], hiddenIds = <String>[];
  var saved = <String>[], awarded = <String>[];
  var choices = <String, int>{};
  var avatar = <int>[];
  String? photo, nameFx;
  var followed = <String>[];
  var more = <String, List<int>>{};
  var frame = 0, glow = 0;
  if (await _vault.read(key: 'token') != null) {
    try {
      final me = await api('me');
      user = me['username'];
      admin = me['admin'] == true;
      verified = me['verified'] != false;
      joined = List<String>.from(me['ponds']);
      follows = List<String>.from(me['following']);
      blocked = List<String>.from(me['blocked']);
      hiddenIds = List<String>.from(me['hidden'] ?? []);
      followed = List<String>.from(me['followedPosts'] ?? []);
      more = {for (final e in (me['moreChoices'] as Map? ?? {}).entries) '${e.key}': List<int>.from(e.value)};
      mine = Map<String, int>.from(me['votes']);
      saved = List<String>.from(me['saved']);
      choices = Map<String, int>.from(me['choices']);
      avatar = List<int>.from(me['avatar']);
      photo = me['photo'];
      nameFx = me['nameFx'];
      frame = me['frame'];
      glow = me['glow'];
      awarded = List<String>.from(me['awarded']);
      final token = await _vault.read(key: 'token');
      if (token != null) await _saveAccounts((await savedAccounts())..[me['username'] as String] = token);
    } catch (e) {
      // A slow or failing server must not make a signed-in person look signed out.
      if (s.user != null && !(e is ApiError && e.status == 401)) rethrow;
    }
  }
  final posts = await api('posts') as List;
  final ponds = await api('ponds') as List;
  try {
    s.bots = Set<String>.from(await api('bots') as List);
  } catch (e) {
    debugPrint('$e'); // A missing label must not stop the feed.
  }
  s.change(() {
    s.ponds = {for (final p in ponds) p['name'] as String: p['rules'] as String};
    s.user = user;
    s.admin = admin;
    s.verified = verified;
    final fresh = [for (final p in posts) parsePost(p, mine, saved, awarded, choices)];
    final merged = keep ? mergeRefresh(s.posts, fresh, morePages: posts.length == 50) : fresh;
    // With older pages still on screen, "load older" continues from where it was.
    if (merged.length == fresh.length) s.cursor = posts.length == 50 ? posts.last['createdAt'] as String : null;
    s.followedPosts
      ..clear()
      ..addAll(followed);
    s.moreChoices
      ..clear()
      ..addAll(more);
    s.avatar = avatar;
    s.photo = photo;
    s.nameFx = _fx(nameFx);
    s.frame = frame;
    s.glow = glow;
    s.joined
      ..clear()
      ..addAll(joined);
    s.blocked
      ..clear()
      ..addAll(blocked);
    s.hiddenIds
      ..clear()
      ..addAll(hiddenIds);
    s.following
      ..clear()
      ..addAll(follows);
    s.posts
      ..clear()
      ..addAll(merged);
  });
}

Future<void> loadComments(Store s, Post post) async {
  if (!online) return;
  final rows = await api('posts/${post.id}/comments') as List;
  var mine = <String, int>{};
  if (s.user != null) mine = Map<String, int>.from((await api('me'))['commentVotes']);
  final byId = <String, Comment>{
    for (final r in rows) r['id']: Comment(r['author']['username'], r['text'], _spans(r['effects']))
      ..id = r['id']
      ..userFlair = r['userFlair']
      ..isMod = r['isMod'] == true
      ..vote = mine[r['id']] ?? 0
      ..scoreHidden = r['scoreHidden'] == true
      ..score = r['score'] - (mine[r['id']] ?? 0)
      ..at = DateTime.parse(r['createdAt'])
      ..sticker = r['sticker']
      ..video = r['video']
      ..image = r['image']
      ..deleted = r['deleted'] == true
      ..edited = r['editedAt'] != null
      ..avatar = List<int>.from(r['author']['avatar'])
      ..photo = r['author']['photo']
      ..nameFx = _fx(r['author']['nameFx'])
      ..frame = r['author']['frame']
  };
  s.change(() {
    post.comments.clear();
    post.commentCount = rows.where((r) => r['deleted'] != true).length;
    for (final r in rows) {
      (byId[r['parentId']]?.replies ?? post.comments).add(byId[r['id']]!);
    }
  });
}

class Account extends StatefulWidget {
  const Account(this.store, {super.key});
  final Store store;
  @override
  State<Account> createState() => _AccountState();
}

class _AccountState extends State<Account> {
  final email = TextEditingController(), password = TextEditingController(), code = TextEditingController();
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: const CupertinoNavigationBar(middle: Text('Log in')),
        child: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
          CupertinoTextField(controller: email, placeholder: 'Email'),
          const SizedBox(height: 12),
          CupertinoTextField(controller: password, placeholder: 'Password', obscureText: true),
          const SizedBox(height: 12),
          // Without this, accounts with two-step sign-in cannot log in at all.
          CupertinoTextField(controller: code, placeholder: t(context, 'Two-factor code (if on)', 'رمز التحقق بخطوتين (إن كان مفعّلاً)')),
          CupertinoButton(
              onPressed: () => Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => const ForgotPassword())),
              child: Text(t(context, 'Forgot password?', 'نسيت كلمة المرور؟'))),
          const SizedBox(height: 16),
          CupertinoButton.filled(
              onPressed: () => sync(context, () async {
                    await signIn('auth/login', {'email': email.text.trim(), 'password': password.text, 'totp': code.text.trim()}, widget.store);
                    if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                  }),
              child: const Text('Log in')),
        ])),
      );
}

Future<void> signIn(String path, Object body, Store s) async {
  final r = await api(path, body);
  await _vault.write(key: 'token', value: r['token']);
  await loadAll(s);
}

/// Returns the stored file name, or null if the person cancelled.
Future<String?> uploadImage({Future<Uint8List?> Function(Uint8List)? edit}) async {
  final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
  if (file == null) return null;
  var bytes = await file.readAsBytes();
  if (edit != null) {
    final edited = await edit(bytes);
    if (edited == null) return null;
    bytes = edited;
  }
  return uploadBytes(bytes);
}

Future<String> uploadBytes(Uint8List bytes) async {
  final req = http.MultipartRequest('POST', Uri.parse('$apiUrl/media'))
    ..headers['authorization'] = 'Bearer ${await _vault.read(key: 'token')}'
    ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: 'upload'));
  final res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 30)));
  final data = jsonDecode(res.body);
  if (res.statusCode >= 400) throw Exception(data['message']);
  return data['name'];
}

/// Picks a clip of up to a minute and uploads it.
Future<String?> uploadVideo() async {
  final file = await ImagePicker().pickVideo(source: ImageSource.gallery, maxDuration: const Duration(minutes: 1));
  if (file == null) return null;
  if (await file.length() > 30 * 1024 * 1024) throw Exception('Video must be under 30 MB');
  final req = http.MultipartRequest('POST', Uri.parse('$apiUrl/media/video'))
    ..headers['authorization'] = 'Bearer ${await _vault.read(key: 'token')}'
    ..files.add(http.MultipartFile.fromBytes('file', await file.readAsBytes(), filename: 'upload'));
  final res = await http.Response.fromStream(await req.send().timeout(const Duration(minutes: 3)));
  final data = jsonDecode(res.body);
  if (res.statusCode >= 400) throw Exception(data['message']);
  return data['name'];
}

/// A small square preview, for poll options.
class PostThumb extends StatelessWidget {
  const PostThumb(this.name, {super.key, this.label = ''});
  final String name, label;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network('$apiUrl/media/$name',
            width: 56, height: 56, fit: BoxFit.cover, semanticLabel: label,
            errorBuilder: (_, __, ___) => const SizedBox(width: 56, height: 56, child: Icon(CupertinoIcons.photo))),
      );
}

class PostImage extends StatelessWidget {
  const PostImage(this.name, {super.key, this.alt = ''});
  final String name, alt;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(children: [
            GestureDetector(
                onTap: () => Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(
                    fullscreenDialog: true, builder: (_) => _Zoom(name, alt))),
                child: Image.network('$apiUrl/media/$name',
                height: 220, width: double.infinity, fit: BoxFit.cover, semanticLabel: alt.isEmpty ? 'Post image' : alt,
                errorBuilder: (_, __, ___) => const SizedBox(height: 60, width: double.infinity, child: Icon(CupertinoIcons.photo)))),
            // Opens the full picture in the device browser, which can save it.
            PositionedDirectional(
                top: 6,
                end: 6,
                child: CupertinoButton(
                    padding: const EdgeInsets.all(10),
                    color: const Color(0x99000000),
                    borderRadius: BorderRadius.circular(22),
                    onPressed: () => sync(context, () async {
                          if (!await launchUrl(Uri.parse('$apiUrl/media/$name'), mode: LaunchMode.externalApplication)) {
                            throw Exception('Could not open the picture');
                          }
                        }),
                    child: Icon(CupertinoIcons.arrow_down_to_line, size: 20, color: CupertinoColors.white,
                        semanticLabel: t(context, 'Download picture', 'تنزيل الصورة')))),
          ]),
        ),
      );
}

class _Zoom extends StatelessWidget {
  const _Zoom(this.name, this.alt);
  final String name, alt;
  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        backgroundColor: CupertinoColors.black,
        child: SafeArea(
            child: Stack(children: [
          Positioned.fill(child: InteractiveViewer(maxScale: 5, child: Image.network('$apiUrl/media/$name', semanticLabel: alt,
              loadingBuilder: (_, image, progress) => progress == null ? image : const Center(child: CupertinoActivityIndicator(color: CupertinoColors.white)),
              errorBuilder: (_, __, ___) => const Center(child: Icon(CupertinoIcons.photo, color: CupertinoColors.white, size: 48))))),
          CupertinoButton(
              onPressed: () => Navigator.pop(context),
              child: Icon(CupertinoIcons.xmark_circle_fill, color: CupertinoColors.white, size: 30, semanticLabel: t(context, 'Close', 'إغلاق'))),
        ])),
      );
}

Post parsePost(dynamic p, Map<String, int> mine, List<String> saved, List<String> awarded, Map<String, int> choices) =>
    Post(p['pondId'], p['author']['username'], p['text'],
              fx: _spans(p['effects']),
              score: p['score'] - (mine[p['id']] ?? 0),
              age: DateTime.now().difference(DateTime.parse(p['createdAt'])).inHours)
            ..id = p['id']
            ..commentCount = p['commentCount'] ?? 0
            ..shared = p['repostOf'] != null
            ..original = p['original']
            ..userFlair = p['userFlair']
            ..sticker = p['sticker']
            ..image = p['image']
            ..vote = mine[p['id']] ?? 0
            ..edited = p['editedAt'] != null
            ..saved = saved.contains(p['id'])
            ..awarded = awarded.contains(p['id'])
            ..awards = p['_count']['awards']
            ..link = p['link']
            ..flair = p['flair']
            ..commentMode = p['commentMode']
            ..locked = p['locked'] == true
            ..pinned = p['pinned'] == true
            ..avatar = List<int>.from(p['author']['avatar'])
            ..photo = p['author']['photo']
            ..nameFx = _fx(p['author']['nameFx'])
            ..frame = p['author']['frame']
            ..video = p['video']
            ..ai = p['ai'] == true
            ..images = List<String>.from(p['images'])
            ..poll = List<String>.from(p['poll'])
            ..counts = List<int>.from(p['counts'])
            ..choice = choices[p['id']]
            ..at = DateTime.parse(p['createdAt'])
            ..pollEndsAt = DateTime.tryParse(p['pollEndsAt'] ?? '')
            ..pollSealed = p['pollSealed'] == true
            ..alts = List<String>.from(p['alts'] ?? [])
            ..scoreHidden = p['scoreHidden'] == true
            ..flagged = p['flagged'] == true
            ..pollMulti = p['pollMulti'] == true
            ..voters = p['voters'] ?? 0
            ..series = p['series'] ?? ''
            ..coauthor = p['coauthor']
            ..pollImages = List<String>.from(p['pollImages'] ?? []);

/// Adds one author's posts to the store so votes and saves work on them.
Future<void> loadAuthor(Store s, String name) async {
  if (!online) return;
  final me = s.user == null ? null : await api('me');
  final mine = Map<String, int>.from(me?['votes'] ?? {});
  final saved = List<String>.from(me?['saved'] ?? []);
  final awarded = List<String>.from(me?['awarded'] ?? []);
  final choices = Map<String, int>.from(me?['choices'] ?? {});
  final rows = await api('posts?author=${Uri.encodeQueryComponent(name)}') as List;
  final have = {for (final p in s.posts) p.id};
  s.change(() => s.posts.addAll([
        for (final p in rows)
          if (!have.contains(p['id'])) parsePost(p, mine, saved, awarded, choices)
      ]));
}

/// Adds posts to the store, with this person's votes and saves, skipping known ones.
Future<void> _addPosts(Store s, List rows) async {
  final me = s.user == null ? null : await api('me');
  final mine = Map<String, int>.from(me?['votes'] ?? {});
  final saved = List<String>.from(me?['saved'] ?? []);
  final awarded = List<String>.from(me?['awarded'] ?? []);
  final choices = Map<String, int>.from(me?['choices'] ?? {});
  final have = {for (final p in s.posts) p.id};
  s.change(() => s.posts.addAll([
        for (final p in rows)
          if (!have.contains(p['id'])) parsePost(p, mine, saved, awarded, choices)
      ]));
}

/// Every post of one series, oldest first.
Future<List<Post>> loadSeries(Store s, String author, String series) async {
  if (online) {
    await _addPosts(s, await api('posts?author=${Uri.encodeQueryComponent(author)}&series=${Uri.encodeQueryComponent(series)}') as List);
  }
  return s.posts.where((p) => p.author == author && p.series == series).toList()..sort((a, b) => b.age - a.age);
}

/// A pond's own newest posts; the home feed alone holds only a few of them.
Future<void> loadPond(Store s, String name) async =>
    _addPosts(s, await api('posts?pond=${Uri.encodeQueryComponent(name)}') as List);

/// The next, older page of the feed.
Future<void> loadMore(Store s) async {
  final before = s.cursor;
  if (before == null || s.loadingMore) return;
  s.change(() => s.loadingMore = true);
  try {
    final rows = await api('posts?before=${Uri.encodeQueryComponent(before)}') as List;
    await _addPosts(s, rows);
    s.cursor = rows.length == 50 ? rows.last['createdAt'] as String : null;
  } finally {
    s.change(() => s.loadingMore = false);
  }
}

/// Returns the post from the store, fetching it first if needed.
Future<Post> fetchPost(Store s, String id) async {
  if (!s.posts.any((p) => p.id == id)) await _addPosts(s, [await api('posts/$id')]);
  return s.posts.firstWhere((p) => p.id == id);
}

/// The server ends every other session and returns a new token for this one.
Future<void> changePassword(String current, String next) async {
  final r = await api('account/password', {'current': current, 'next': next});
  await _vault.write(key: 'token', value: r['token']);
}

/// Uploads a PDF or text file and returns its stored name.
Future<String> uploadDocument(Uint8List bytes) async {
  final req = http.MultipartRequest('POST', Uri.parse('$apiUrl/media/file'))
    ..headers['authorization'] = 'Bearer ${await _vault.read(key: 'token')}'
    ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: 'upload'));
  final res = await http.Response.fromStream(await req.send().timeout(const Duration(minutes: 1)));
  final data = jsonDecode(res.body);
  if (res.statusCode >= 400) throw Exception(data['message']);
  return data['name'];
}

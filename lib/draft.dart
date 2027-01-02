import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'models.dart';
import 'theme.dart';

const maxDrafts = 20;
const _vault = FlutterSecureStorage();

/// Everything the composer holds, so a draft comes back exactly as it was.
class Draft {
  Draft({required this.id, required this.pond, required this.text, this.spans = const [], this.sticker, this.flair,
      this.link = '', this.poll = '', this.delay = 0, this.image, this.video, this.ai = false, this.images = const [],
      this.pollDays = 0, this.hideResults = false, this.pollMulti = false, this.series = '', this.optionImages = const {}, this.alts = const {}});
  final int pollDays;
  final bool hideResults, pollMulti;
  final String series;
  final Map<String, String> optionImages;
  final Map<String, String> alts; // image name to description
  final int id; // time it was first saved, in milliseconds
  final String pond, text, link, poll;
  final List<Span> spans;
  final String? sticker, flair, image, video;
  final int delay;
  final bool ai;
  final List<String> images;

  Map<String, Object?> toJson() => {
        'id': id, 'pond': pond, 'text': text, 'sticker': sticker, 'flair': flair, 'link': link, 'poll': poll,
        'delay': delay, 'image': image, 'video': video, 'ai': ai, 'images': images,
        'pollDays': pollDays, 'hideResults': hideResults, 'pollMulti': pollMulti, 'series': series, 'optionImages': optionImages, 'alts': alts,
        'spans': [for (final s in spans) {'start': s.start, 'end': s.end, 'fx': s.fx.name}],
      };

  factory Draft.fromJson(Map<String, dynamic> j) => Draft(
        id: j['id'], pond: j['pond'], text: j['text'], sticker: j['sticker'], flair: j['flair'],
        link: j['link'] ?? '', poll: j['poll'] ?? '', delay: j['delay'] ?? 0, image: j['image'], video: j['video'], ai: j['ai'] == true,
        images: List<String>.from(j['images'] ?? []),
        pollDays: j['pollDays'] ?? 0, hideResults: j['hideResults'] == true, pollMulti: j['pollMulti'] == true, series: j['series'] ?? '', optionImages: Map<String, String>.from(j['optionImages'] ?? {}), alts: Map<String, String>.from(j['alts'] ?? {}),
        spans: [for (final s in j['spans'] ?? []) Span(s['start'], s['end'], Fx.values.byName(s['fx']))],
      );
}

/// Throws when storage cannot be read, so a save never replaces drafts it could not see.
/// One damaged draft is skipped instead of hiding the rest.
Future<List<Draft>> _read(String? user) async {
  final raw = await _vault.read(key: 'drafts_$user');
  final out = <Draft>[];
  for (final j in raw == null ? const [] : jsonDecode(raw) as List) {
    try {
      out.add(Draft.fromJson(j));
    } catch (e) {
      debugPrint('$e');
    }
  }
  return out;
}

/// Drafts stay on this device, one list per account.
Future<List<Draft>> loadDrafts(String? user) async {
  try {
    return await _read(user);
  } catch (e) {
    debugPrint('$e');
    return [];
  }
}

Future<void> _write(String? user, List<Draft> all) =>
    _vault.write(key: 'drafts_$user', value: jsonEncode([for (final d in all) d.toJson()]));

/// Newest first; saving the same draft again replaces it.
Future<void> putDraft(String? user, Draft draft) async {
  final rest = (await _read(user)).where((d) => d.id != draft.id);
  await _write(user, [draft, ...rest].take(maxDrafts).toList());
}

Future<void> removeDraft(String? user, int id) async =>
    _write(user, (await _read(user)).where((d) => d.id != id).toList());

/// Pops with the chosen draft.
class Drafts extends StatefulWidget {
  const Drafts(this.user, {super.key});
  final String? user;
  @override
  State<Drafts> createState() => _DraftsState();
}

class _DraftsState extends State<Drafts> {
  List<Draft>? drafts;

  Future<void> load() async {
    final all = await loadDrafts(widget.user);
    if (mounted) setState(() => drafts = all);
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Drafts', 'المسودات'))),
        child: SafeArea(child: drafts == null
            ? const Center(child: CupertinoActivityIndicator())
            : drafts!.isEmpty
                ? Center(child: Text(t(context, 'No drafts yet.', 'لا توجد مسودات بعد.')))
                : ListView(children: [
                    for (final d in drafts!)
                      CupertinoListTile(
                          title: Text(d.text.isEmpty ? t(context, '(no text)', '(بدون نص)') : d.text),
                          subtitle: Text('p/${d.pond} · ${DateTime.fromMillisecondsSinceEpoch(d.id).toString().substring(0, 16)}'),
                          onTap: () => Navigator.pop(context, d),
                          trailing: CupertinoButton(
                              padding: EdgeInsets.zero,
                              onPressed: () async {
                                await removeDraft(widget.user, d.id);
                                await load();
                              },
                              child: Icon(CupertinoIcons.trash, semanticLabel: t(context, 'Delete draft', 'حذف المسودة')))),
                  ])),
      );
}

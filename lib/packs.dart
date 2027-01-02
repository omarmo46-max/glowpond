import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Folder of this public repository that holds the downloadable stickers.
const packsUrl = String.fromEnvironment('PACKS_URL',
    defaultValue: 'https://raw.githubusercontent.com/omarmo46-max/glowpond/main/stickers');

/// The only stickers shipped inside the app.
const bundled = {'bloop_happy','bloop_wink','bloop_laugh','bloop_love','bloop_surprised','bloop_shy','bloop_sad','bloop_party','frog_laugh','frog_cry','frog_love','frog_gg','frog_hype','frog_shock'};

const packs = <String, List<String>>{
  'bloop': ['bloop_typing', 'bloop_tea', 'bloop_cool', 'bloop_dance', 'bloop_facepalm', 'bloop_cry', 'bloop_hype', 'bloop_shock', 'bloop_glow', 'bloop_sleepy','bloop_frozen','bloop_lost','bloop_pipe'],
  'cat': ['cat_happy','cat_love','cat_sleep','cat_cry','cat_cool','cat_shock'],
  'ghost': ['ghost_joy','ghost_wow','ghost_sleep'],
  'food': ['food_pizza','food_taco','food_donut'],
  'game': ['game_pad','game_wow','game_dice'],
  'fun': ['beach','boxer','chef','flex','king','nope','party','rage','run'],
  'frog': ['frog_blink','frog_tea','frog_cool','frog_dance','frog_facepalm','frog_sleep'],
};

Directory? _dir;

Future<void> initPacks() async {
  try {
    _dir = await Directory('${(await getApplicationSupportDirectory()).path}/stickers').create(recursive: true);
  } catch (e) {
    debugPrint('$e'); // Downloads stay off, stickers still load from the network.
  }
}

bool _saved(String file) => _dir != null && File('${_dir!.path}/$file').existsSync();

bool installed(String name) => bundled.contains(name) || (_saved('$name.png') && _saved('$name.webp'));

/// Stickers from before the new art are drawn with the closest new one.
const _old = {'cry': 'bloop_sad', 'sleep': 'bloop_sleepy', 'gg': 'bloop_wink', 'hype': 'bloop_party'};

ImageProvider stickerImage(String name, bool stillImage) {
  name = _old[name] ?? name;
  if (!bundled.contains(name) && !packs.values.any((p) => p.contains(name))) name = 'bloop_happy';
  final file = '$name.${stillImage ? 'png' : 'webp'}';
  if (bundled.contains(name)) return AssetImage('assets/stickers/$file');
  if (_saved(file)) return FileImage(File('${_dir!.path}/$file'));
  // Someone else's post can use a pack that is not downloaded yet.
  return NetworkImage('$packsUrl/$file');
}

/// Whether a sticker belongs to a pack, counting the ones shipped in the app.
bool inPack(String name, String pack) =>
    packs[pack]!.contains(name) || (bundled.contains(name) && name.startsWith('${pack}_'));

/// Downloads one pack. A file appears only after it arrived completely.
Future<void> downloadPack(String pack, void Function(double) progress) async {
  final dir = _dir;
  if (dir == null) throw const FileSystemException('No storage');
  final files = [for (final n in packs[pack]!) ...['$n.png', '$n.webp']];
  for (var i = 0; i < files.length; i++) {
    if (!_saved(files[i])) {
      final res = await http.get(Uri.parse('$packsUrl/${files[i]}')).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw HttpException('${res.statusCode} ${files[i]}');
      final part = File('${dir.path}/${files[i]}.part');
      await part.writeAsBytes(res.bodyBytes, flush: true);
      await part.rename('${dir.path}/${files[i]}');
    }
    progress((i + 1) / files.length);
  }
}

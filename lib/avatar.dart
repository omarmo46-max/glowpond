import 'rank.dart';
import 'dart:math';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'api.dart';
import 'models.dart';
import 'theme.dart';

/// Option counts per slot. Must match AVATAR_LIMITS on the server.
const avatarLimits = [6, 8, 8, 6, 6, 5, 8, 8, 7, 6, 8];
const _skin = [Color(0xFFFFE0C7), Color(0xFFF6C7A1), Color(0xFFE0A878), Color(0xFFC08253), Color(0xFF8D5A3B), Color(0xFF5C3A28)];
const _tint = [Color(0xFF2B2438), Color(0xFF7A4A2E), Color(0xFFF2C14E), pink, teal, violet, Color(0xFFE8EAF6), Color(0xFFE5484D)];

List<int> validAvatar(List<int> a) => a.length == avatarLimits.length ? a : List.filled(avatarLimits.length, 0);

/// Pictures given to people who have not chosen their own.
const defaultAvatars = 24;

/// The same name always gets the same picture, on every device and run.
int defaultAvatarFor(String name) =>
    name.toLowerCase().codeUnits.fold(7, (hash, c) => (hash * 31 + c) & 0x3fffffff) % defaultAvatars;

class Avatar extends StatelessWidget {
  const Avatar(this.a, {super.key, this.size = 36, this.photo, this.name});
  final List<int> a;
  final double size;
  final String? photo;
  final String? name; // picks the default picture
  @override
  Widget build(BuildContext context) {
    final face = validAvatar(a);
    // A character built in the avatar editor is the person's own choice.
    final drawn = name != null && face.every((v) => v == 0)
        ? Image.asset('assets/art/avatars/${defaultAvatarFor(name!)}.webp', width: size, height: size, fit: BoxFit.cover)
        : CustomPaint(size: Size.square(size), painter: _Face(face));
    return Semantics(
      label: 'Avatar',
      child: Ranked(name, (_, i) => rankRing(i, size, ClipOval(child: SizedBox.square(dimension: size, child: photo != null && online
          ? Image.network('$apiUrl/media/$photo', fit: BoxFit.cover, errorBuilder: (_, __, ___) => drawn)
          : drawn)))),
    );
  }
}

class _Face extends CustomPainter {
  _Face(this.a);
  final List<int> a;
  @override
  bool shouldRepaint(_Face old) => old.a.join() != a.join();

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 100);
    Paint fill(Color x) => Paint()..color = x;
    final ink = Paint()..color = navy..style = PaintingStyle.stroke..strokeWidth = 1.6..strokeCap = StrokeCap.round;
    void shape(Path p, Color x) {
      c.drawPath(p, fill(x));
      c.drawPath(p, ink);
    }
    Path oval(double x, double y, double w, double h) => Path()..addOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h));
    Path poly(List<double> v) => Path()..addPolygon([for (var i = 0; i < v.length; i += 2) Offset(v[i], v[i + 1])], true);

    final [skin, hair, hairColor, eyes, eyeColor, mouth, outfit, outfitColor, extra, pet, back] = a;
    final h = _tint[hairColor], s = _skin[skin], cloth = _tint[outfitColor];
    c.drawRect(const Rect.fromLTWH(0, 0, 100, 100), fill(Color.lerp(_tint[back], navy, .45)!));

    // Back hair: long, bob, twin tails, ponytail.
    if (hair == 1) shape(poly([24, 35, 76, 35, 84, 88, 16, 88]), h);
    if (hair == 2) shape(oval(50, 46, 62, 60), h);
    if (hair == 3) {
      shape(oval(17, 56, 18, 46), h);
      shape(oval(83, 56, 18, 46), h);
    }
    if (hair == 4) shape(oval(80, 38, 22, 44), h);

    // Outfit: tee, hoodie, suit, sailor, V-neck, stripes, overalls, hero.
    shape(Path()..moveTo(18, 102)..quadraticBezierTo(22, 72, 50, 72)..quadraticBezierTo(78, 72, 82, 102)..close(), cloth);
    final white = CupertinoColors.white;
    if (outfit == 1) shape(oval(50, 77, 36, 14), Color.lerp(cloth, navy, .25)!);
    if (outfit == 2) {
      shape(poly([40, 74, 60, 74, 50, 96]), white);
      shape(poly([47, 78, 53, 78, 52, 92, 50, 95, 48, 92]), pink);
    }
    if (outfit == 3) shape(poly([30, 76, 70, 76, 50, 92]), white);
    if (outfit == 4) shape(poly([40, 73, 60, 73, 50, 84]), s);
    if (outfit == 5) {
      for (final y in [84.0, 93.0]) {
        c.drawLine(Offset(26, y), Offset(74, y), Paint()..color = white..strokeWidth = 4);
      }
    }
    if (outfit == 6) shape(poly([36, 74, 42, 74, 42, 84, 58, 84, 58, 74, 64, 74, 66, 100, 34, 100]), const Color(0xFF3F6DB3));
    if (outfit == 7) shape(poly([50, 80, 58, 87, 50, 97, 42, 87]), yellow);

    shape(Path()..addRect(const Rect.fromLTWH(44, 62, 12, 13)), s);
    shape(oval(28, 49, 9, 12), s);
    shape(oval(72, 49, 9, 12), s);
    shape(Path()..moveTo(29, 40)..quadraticBezierTo(29, 72, 50, 73)..quadraticBezierTo(71, 72, 71, 40)..quadraticBezierTo(50, 14, 29, 40)..close(), s);

    // Eyes: big, happy, sleepy, sparkle, sharp, wink.
    for (final x in [40.0, 60.0]) {
      final closed = eyes == 1 || (eyes == 5 && x > 50);
      if (closed) {
        c.drawArc(Rect.fromCenter(center: Offset(x, 51), width: 11, height: 9), pi, pi, false, ink..strokeWidth = 2.2);
      } else {
        final tall = eyes == 2 ? 6.0 : eyes == 4 ? 8.0 : 13.0;
        shape(oval(x, 50, 11, tall), white);
        c.drawPath(oval(x, 51, 7.5, tall - 2), fill(_tint[eyeColor]));
        c.drawPath(oval(x, 51.5, 3.5, tall / 2.4), fill(navy));
        c.drawCircle(Offset(x + 2, 48), eyes == 3 ? 2.6 : 1.6, fill(white));
        if (eyes == 3) c.drawCircle(Offset(x - 2, 53), 1.2, fill(white));
      }
      ink.strokeWidth = 1.6;
      c.drawLine(Offset(x - 5, eyes == 4 ? (x < 50 ? 40.0 : 43.0) : 40.5), Offset(x + 5, eyes == 4 ? (x < 50 ? 43.0 : 40.0) : 40.5), ink);
      c.drawPath(oval(x + (x < 50 ? -5 : 5), 59, 8, 4), fill(pink.withValues(alpha: .4)));
    }

    // Mouth: smile, open, cat, flat, surprised.
    if (mouth == 0) c.drawArc(const Rect.fromLTWH(44, 56, 12, 9), .2, pi - .4, false, ink);
    if (mouth == 1) shape(Path()..moveTo(43, 62)..quadraticBezierTo(50, 75, 57, 62)..close(), const Color(0xFF8C2F4B));
    if (mouth == 2) {
      c.drawArc(const Rect.fromLTWH(43, 60, 7, 6), 0, pi, false, ink);
      c.drawArc(const Rect.fromLTWH(50, 60, 7, 6), 0, pi, false, ink);
    }
    if (mouth == 3) c.drawLine(const Offset(45, 65), const Offset(55, 65), ink);
    if (mouth == 4) shape(oval(50, 65, 6, 8), const Color(0xFF8C2F4B));

    // Front hair: short, long, bob, twin, pony, spiky, curly, none.
    if (hair < 5) {
      shape(Path()..moveTo(26, 48)..quadraticBezierTo(22, 14, 50, 17)..quadraticBezierTo(80, 14, 74, 48)
        ..lineTo(66, 32)..lineTo(58, 39)..lineTo(52, 29)..lineTo(42, 39)..lineTo(34, 32)..close(), h);
    }
    if (hair == 5) shape(poly([26, 44, 20, 20, 34, 27, 36, 7, 49, 21, 62, 5, 65, 24, 82, 17, 74, 44, 62, 30, 50, 36, 38, 30]), h);
    if (hair == 6) {
      for (final p in const [Offset(30, 36), Offset(34, 25), Offset(45, 19), Offset(57, 19), Offset(67, 26), Offset(71, 37)]) {
        shape(oval(p.dx, p.dy, 17, 17), h);
      }
    }

    // Accessory: none, glasses, shades, headphones, crown, cat ears, cap.
    if (extra == 1 || extra == 2) {
      for (final x in [40.0, 60.0]) {
        if (extra == 2) c.drawPath(oval(x, 50, 16, 13), fill(navy));
        c.drawPath(oval(x, 50, 16, 13), ink);
      }
      c.drawLine(const Offset(48, 49), const Offset(52, 49), ink);
    }
    if (extra == 3) {
      c.drawArc(const Rect.fromLTWH(24, 13, 52, 60), pi, pi, false, Paint()..style = PaintingStyle.stroke..strokeWidth = 4..color = navy);
      shape(oval(25, 49, 11, 18), teal);
      shape(oval(75, 49, 11, 18), teal);
    }
    if (extra == 4) shape(poly([36, 22, 33, 4, 43, 13, 50, 2, 57, 13, 67, 4, 64, 22]), yellow);
    if (extra == 5) {
      shape(poly([28, 29, 27, 6, 45, 19]), h);
      shape(poly([72, 29, 73, 6, 55, 19]), h);
    }
    if (extra == 6) shape(Path()..moveTo(27, 32)..quadraticBezierTo(50, 0, 73, 32)..lineTo(88, 35)..lineTo(27, 35)..close(), cloth);

    // Companion: none, cat, frog, dog, bird, axolotl.
    if (pet > 0) {
      final body = const [Color(0xFFFFA94D), Color(0xFF6BCB4B), Color(0xFFC79A6B), Color(0xFF4FC3F7), pink][pet - 1];
      if (pet == 1) shape(poly([70, 80, 70, 66, 78, 74, 86, 66, 88, 80]), body);
      if (pet == 3) {
        shape(oval(68, 82, 9, 18), Color.lerp(body, navy, .35)!);
        shape(oval(90, 82, 9, 18), Color.lerp(body, navy, .35)!);
      }
      if (pet == 5) {
        for (final y in [74.0, 81.0, 88.0]) {
          c.drawLine(Offset(66, y), Offset(92, 162 - y), Paint()..color = violet..strokeWidth = 3..strokeCap = StrokeCap.round);
        }
      }
      shape(oval(79, 82, 22, 19), body);
      for (final x in [75.0, 83.0]) {
        if (pet == 2) shape(oval(x, 73, 8, 8), body);
        c.drawCircle(Offset(x, pet == 2 ? 73 : 80), 1.8, fill(navy));
      }
      if (pet == 4) shape(poly([76, 84, 82, 84, 79, 89]), yellow);
    }
  }
}

class AvatarMaker extends ConsumerStatefulWidget {
  const AvatarMaker({super.key});
  @override
  ConsumerState<AvatarMaker> createState() => _MakerState();
}

class _MakerState extends ConsumerState<AvatarMaker> {
  late var a = [...validAvatar(ref.read(storeProvider).avatar)];
  late String? photo = ref.read(storeProvider).photo;
  var slot = 0;
  var busy = false;

  Future<void> upload() async {
    setState(() => busy = true);
    await sync(context, () async {
      final name = await uploadImage();
      if (mounted && name != null) setState(() => photo = name);
    });
    if (mounted) setState(() => busy = false);
  }

  Future<void> save() async {
    final s = ref.read(storeProvider);
    var ok = !online || s.user == null;
    setState(() => busy = true);
    if (!ok) {
      await sync(context, () async {
        await api('me/avatar', {'avatar': a, 'photo': photo});
        ok = true;
      });
    }
    if (!mounted) return;
    setState(() => busy = false);
    if (!ok) return;
    s.change(() {
      s.avatar = a;
      s.photo = photo;
    });
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final names = [
      ('Skin', 'البشرة'), ('Hair', 'الشعر'), ('Hair color', 'لون الشعر'), ('Eyes', 'العيون'), ('Eye color', 'لون العين'),
      ('Mouth', 'الفم'), ('Outfit', 'الملابس'), ('Outfit color', 'لون الملابس'), ('Accessory', 'إكسسوار'),
      ('Pet', 'الرفيق'), ('Background', 'الخلفية'),
    ];
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
          middle: Text(t(context, 'My avatar', 'الأفاتار')),
          trailing: CupertinoButton(padding: EdgeInsets.zero, onPressed: busy ? null : save, child: Text(t(context, 'Save', 'حفظ')))),
      child: SafeArea(child: Column(children: [
        const SizedBox(height: 12),
        Avatar(a, size: 150, photo: photo, name: ref.read(storeProvider).user),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          CupertinoButton(
              onPressed: () => setState(() {
                    a = [for (final n in avatarLimits) Random().nextInt(n)];
                    photo = null;
                  }),
              child: Text(t(context, 'Surprise me', 'عشوائي'))),
          if (online && ref.watch(storeProvider).user != null)
            CupertinoButton(onPressed: busy ? null : upload, child: Text(t(context, 'Upload photo', 'ارفع صورة'))),
          if (photo != null)
            CupertinoButton(onPressed: () => setState(() => photo = null), child: Text(t(context, 'Remove photo', 'احذف الصورة'))),
        ]),
        SizedBox(height: 44, child: ListView(scrollDirection: Axis.horizontal, children: [
          for (var i = 0; i < names.length; i++)
            CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                onPressed: () => setState(() => slot = i),
                child: Text(t(context, names[i].$1, names[i].$2),
                    style: TextStyle(fontWeight: slot == i ? FontWeight.w800 : FontWeight.w400))),
        ])),
        Expanded(child: GridView.extent(maxCrossAxisExtent: 100, padding: const EdgeInsets.all(12), mainAxisSpacing: 10, crossAxisSpacing: 10, children: [
          for (var v = 0; v < avatarLimits[slot]; v++)
            GestureDetector(
              onTap: () => setState(() {
                a = [...a]..[slot] = v;
                photo = null;
              }),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(18),
                    border: Border.all(width: 3, color: a[slot] == v ? teal : violet.withValues(alpha: .2))),
                child: Avatar([...a]..[slot] = v, size: 72),
              ),
            ),
        ])),
      ])),
    );
  }
}

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'account.dart';
import 'api.dart';
import 'browse.dart';
import 'devices.dart';
import 'extras_pages.dart';
import 'feed.dart';
import 'models.dart';
import 'profile.dart';
import 'theme.dart';

void _go(BuildContext context, Widget page) =>
    Navigator.of(context, rootNavigator: true).push(CupertinoPageRoute<void>(builder: (_) => page));

Widget _row(BuildContext context, IconData icon, String title, Widget page) => CupertinoListTile(
    leading: Icon(icon), title: Text(title), trailing: const CupertinoListTileChevron(), onTap: () => _go(context, page));

/// «+»: choose the pond, then write.
Future<void> newPost(BuildContext context, Store s) async {
  if (s.user == null) return _go(context, const SignUp());
  final ponds = [...s.joined.where(s.ponds.containsKey), ...s.ponds.keys.where((p) => !s.joined.contains(p))];
  final pond = await showCupertinoModalPopup<String>(
      context: context,
      builder: (c) => CupertinoActionSheet(
            title: Text(t(c, 'Where do you want to post?', 'أين تريد النشر؟')),
            message: Text(t(c, 'An ordinary post is seen by your followers and their followers.', 'المنشور العادي يراه متابعوك ومتابعوهم.')),
            actions: [
              CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, profilePond), child: Text(pondLabel(c, profilePond))),
              for (final p in ponds.where((p) => p != profilePond).take(12)) CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, p), child: Text('p/$p'))
            ],
            cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(c), child: Text(t(c, 'Cancel', 'إلغاء'))),
          ));
  if (pond != null && context.mounted) _go(context, Composer(initialPond: pond));
}

/// «أنت»: everything about the account, grouped.
class MePage extends ConsumerWidget {
  const MePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(storeProvider).user;
    Widget group(String title, List<Widget> rows) => CupertinoListSection.insetGrouped(header: Text(title), children: rows);
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'You', 'أنت'))),
      child: SafeArea(child: ListView(children: [
        if (user == null)
          Padding(
              padding: const EdgeInsets.all(24),
              child: CupertinoButton.filled(onPressed: () => _go(context, const SignUp()), child: Text(t(context, 'Create an account', 'إنشاء حساب'))))
        else
          group(user, [
            _row(context, CupertinoIcons.person_crop_circle, t(context, 'Profile', 'الملف الشخصي'), UserPage(user)),
            _row(context, CupertinoIcons.doc_text, t(context, 'My posts', 'منشوراتي'), const MyPosts()),
            _row(context, CupertinoIcons.rosette, t(context, 'Missions and badges', 'المهام والشارات'), const Achievements()),
            if (online) _row(context, CupertinoIcons.device_phone_portrait, t(context, 'Devices', 'الأجهزة'), const Devices()),
          ]),
        group(t(context, 'Browse', 'التصفّح'), [
          _row(context, CupertinoIcons.compass, t(context, 'Explore', 'استكشاف'), const Explore()),
          _row(context, CupertinoIcons.clock, t(context, 'View history', 'سجل المشاهدة'), const ViewHistory()),
        ]),
      ])),
    );
  }
}

/// Settings of your own profile, away from what visitors see.
class ProfileSettings extends StatefulWidget {
  const ProfileSettings(this.name, {super.key});
  final String name;
  @override
  State<ProfileSettings> createState() => _SettingsState();
}

class _SettingsState extends State<ProfileSettings> {
  Map info = {};
  final status = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  @override
  void dispose() {
    status.dispose();
    super.dispose();
  }

  Future<void> load() => sync(context, () async {
        final r = await api('users/${widget.name}') as Map;
        if (!mounted) return;
        setState(() => info = r);
        status.text = '${r['status'] ?? ''}';
      });

  Future<void> save(String path, Map body) => sync(context, () async {
        await api(path, body);
        await load();
      });

  @override
  Widget build(BuildContext context) {
    final views = {
      'all': t(context, 'Everyone', 'الجميع'),
      'following': t(context, 'People I follow', 'من أتابعهم'),
      'none': t(context, 'Only me', 'أنا فقط'),
    };
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'Status and privacy', 'الحالة والخصوصية'))),
      child: SafeArea(child: info.isEmpty
          ? const Center(child: CupertinoActivityIndicator())
          : ListView(children: [
              CupertinoListSection.insetGrouped(header: Text(t(context, 'Status', 'الحالة')), children: [
                CupertinoTextField.borderless(controller: status, maxLength: 60, padding: const EdgeInsets.all(16), placeholder: t(context, 'Write your status', 'اكتب حالتك')),
                CupertinoButton(onPressed: () => save('me/status', {'status': status.text}), child: Text(t(context, 'Save', 'حفظ'))),
              ]),
              CupertinoListSection.insetGrouped(header: Text(t(context, 'Who can see my details', 'من يمكنه رؤية تفاصيل ملفي')), children: [
                for (final e in views.entries)
                  CupertinoListTile(
                      title: Text(e.value),
                      trailing: info['profileView'] == e.key ? const Icon(CupertinoIcons.check_mark) : null,
                      onTap: () => save('me/profile-view', {'view': e.key})),
              ]),
              CupertinoListSection.insetGrouped(children: [
                CupertinoListTile(
                    title: Text(t(context, 'Hide follower counts', 'إخفاء أعداد المتابعين')),
                    trailing: CupertinoSwitch(value: info['hideFollows'] == true, onChanged: (v) => save('me/hide-follows', {'hidden': v}))),
              ]),
            ])),
    );
  }
}

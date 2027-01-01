import 'package:flutter/cupertino.dart';
import 'api.dart';
import 'theme.dart';

class AdForm extends StatefulWidget {
  const AdForm({super.key});
  @override
  State<AdForm> createState() => _FormState();
}

class _FormState extends State<AdForm> {
  final text = TextEditingController(), url = TextEditingController();
  final days = TextEditingController(text: '7'), perRun = TextEditingController(text: '3');
  var placement = 'feed', busy = false;
  String? image, error;

  @override
  void dispose() {
    for (final c in [text, url, days, perRun]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    final d = int.tryParse(days.text), n = int.tryParse(perRun.text), link = Uri.tryParse(url.text.trim());
    final ok = text.text.trim().isNotEmpty && link?.scheme == 'https' && link!.host.isNotEmpty && d != null && d >= 1 && d <= 365 && n != null && n >= 1 && n <= 20;
    setState(() => error = ok
        ? null
        : t(context, 'Needs a text, an https link, 1-365 days and 1-20 views.', 'يلزم وصف ورابط https ومدة من 1 إلى 365 يوماً وتكرار من 1 إلى 20.'));
    if (!ok) return;
    setState(() => busy = true);
    await sync(context, () async {
      await api('admin/ads', {'text': text.text.trim(), 'url': url.text.trim(), 'image': image, 'placement': placement, 'days': d, 'perRun': n});
      if (mounted) Navigator.pop(context);
    });
    if (mounted) setState(() => busy = false);
  }

  Widget field(TextEditingController c, String hint, [TextInputType? type]) => Padding(
      padding: const EdgeInsets.only(bottom: 12), child: CupertinoTextField(controller: c, placeholder: hint, keyboardType: type));

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(middle: Text(t(context, 'New ad', 'إعلان جديد'))),
        child: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
          field(text, t(context, 'Description', 'الوصف')),
          field(url, 'https://', TextInputType.url),
          Text(t(context, 'Days it runs', 'مدة العرض بالأيام')),
          field(days, '7', TextInputType.number),
          Text(t(context, 'Views per person per app run', 'مرات الظهور لكل شخص في كل تشغيل')),
          field(perRun, '3', TextInputType.number),
          CupertinoSlidingSegmentedControl<String>(
              groupValue: placement,
              onValueChanged: (v) => setState(() => placement = v!),
              children: {'feed': Text(t(context, 'Home', 'الرئيسية')), 'post': Text(t(context, 'Inside a post', 'داخل المنشور'))}),
          CupertinoButton(
              onPressed: () => sync(context, () async {
                    final name = await uploadImage();
                    if (mounted && name != null) setState(() => image = name);
                  }),
              child: Text(image == null ? t(context, 'Add a picture (optional)', 'أضف صورة (اختياري)') : t(context, 'Picture added', 'تمت إضافة الصورة'))),
          if (error != null) Text(error!, style: const TextStyle(color: CupertinoColors.systemRed)),
          CupertinoButton.filled(onPressed: busy ? null : save, child: Text(t(context, 'Publish', 'نشر'))),
        ])),
      );
}

/// Sends a complaint to the admins.
Future<void> sendFeedback(BuildContext context) async {
  final field = TextEditingController();
  final send = await showCupertinoDialog<bool>(
      context: context,
      builder: (d) => CupertinoAlertDialog(
            title: Text(t(d, 'Complaint or suggestion', 'شكوى أو اقتراح')),
            content: CupertinoTextField(controller: field, minLines: 3, maxLines: 6, maxLength: 1000),
            actions: [
              CupertinoDialogAction(onPressed: () => Navigator.pop(d, false), child: Text(t(d, 'Cancel', 'إلغاء'))),
              CupertinoDialogAction(onPressed: () => Navigator.pop(d, true), child: Text(t(d, 'Send', 'إرسال'))),
            ],
          ));
  if (send != true || field.text.trim().length < 5 || !context.mounted) return;
  await sync(context, () => api('feedback', {'text': field.text.trim()}));
}

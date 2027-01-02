import 'package:flutter/cupertino.dart';
import 'theme.dart';

/// Set with --dart-define=SUPPORT_EMAIL=you@example.com
const supportEmail = String.fromEnvironment('SUPPORT_EMAIL');

class InfoPage extends StatelessWidget {
  const InfoPage.privacy({super.key}) : privacy = true;
  const InfoPage.rules({super.key}) : privacy = false;
  final bool privacy;

  @override
  Widget build(BuildContext context) {
    final sections = privacy
        ? [
            (t(context, 'What we keep', 'ما نحتفظ به'),
             t(context, 'Your email, username, birth date, a scrambled (hashed) password, and what you do here: posts, comments, messages, votes, follows, saves and images.',
                 'بريدك الإلكتروني واسم المستخدم وتاريخ الميلاد وكلمة المرور مشفرة بشكل لا يُعكس (hash)، وما تفعله هنا: المنشورات والتعليقات والرسائل والتصويت والمتابعة والمحفوظات والصور.')),
            (t(context, 'Who can see it', 'من يراه'),
             t(context, 'Posts, comments and your profile are public. Your email and birth date are not. Messages are not end-to-end encrypted, and admins can read messages that someone reports.',
                 'المنشورات والتعليقات وصفحتك عامة. البريد الإلكتروني وتاريخ الميلاد لا يظهران. الرسائل ليست مشفرة من طرف إلى طرف، ويستطيع المشرف العام قراءة الرسائل المُبلَّغ عنها.')),
            (t(context, 'Photos', 'الصور'),
             t(context, 'Uploaded photos are re-encoded, which removes hidden details such as location.',
                 'نعيد ترميز الصور المرفوعة، فتُحذف البيانات المخفية مثل الموقع.')),
            (t(context, 'Other services', 'خدمات أخرى'),
             t(context, 'The app downloads fonts from Google Fonts. Emails with codes go through our email provider.',
                 'يُنزّل التطبيق الخطوط من Google Fonts. وتمر رسائل الرموز عبر مزود البريد.')),
            (t(context, 'Crashes, files and location', 'الأعطال والملفات والموقع'),
             t(context, 'If the app fails, the error text and your device type are sent without your account name and kept 30 days. Files and a location are only shared when you send them in a chat.',
                 'إذا حدث عطل، يُرسل نص الخطأ ونوع الجهاز دون اسم حسابك ويُحفظ 30 يوماً. لا تُشارك الملفات والموقع إلا حين ترسلها في محادثة.')),
            (t(context, 'Your choices', 'اختياراتك'),
             t(context, 'In Settings you can copy your data or delete your account. Deletion happens after 14 days.',
                 'من الإعدادات يمكنك نسخ بياناتك أو حذف حسابك. يتم الحذف بعد 14 يوماً.')),
          ]
        : [
            (t(context, 'Be kind', 'كن لطيفاً'),
             t(context, 'No bullying, hate or threats.', 'لا تنمر ولا كراهية ولا تهديد.')),
            (t(context, 'Keep it safe', 'حافظ على الأمان'),
             t(context, 'No adult content, nothing illegal, and no sharing of private details about anyone.',
                 'لا محتوى للكبار ولا شيء غير قانوني ولا نشر لمعلومات خاصة عن أي شخص.')),
            (t(context, 'No spam or selling', 'لا سبام ولا بيع'),
             t(context, 'No selling accounts, stolen data or hacking tools.', 'ممنوع بيع الحسابات أو البيانات المسروقة أو أدوات الاختراق.')),
            (t(context, 'If something is wrong', 'إذا حدث خطأ'),
             t(context, 'Report a post, comment or message, or block the person. If your post is removed, you can appeal in Settings.',
                 'أبلغ عن المنشور أو التعليق أو الرسالة، أو احظر الشخص. وإذا أزيل منشورك يمكنك الاستئناف من الإعدادات.')),
          ];
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
          middle: Text(privacy ? t(context, 'Privacy', 'الخصوصية') : t(context, 'Rules', 'القواعد'))),
      child: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
        for (final s in sections) ...[
          Text(s.$1, style: const TextStyle(fontWeight: FontWeight.w700, color: pink)),
          Padding(padding: const EdgeInsets.only(top: 4, bottom: 18), child: Text(s.$2)),
        ],
        if (supportEmail != '') Text('${t(context, 'Contact', 'للتواصل')}: $supportEmail'),
      ])),
    );
  }
}

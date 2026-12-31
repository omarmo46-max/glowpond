# Glowpond (الدفعة 4)

After `flutter create`, run `python tool/setup_platforms.py` to add the permissions and links the app needs.

## التثبيت
1. ثبّت Flutter من https://docs.flutter.dev/get-started/install ثم نفّذ `flutter doctor` وأصلح ما يظهر.
2. حسب المنصة:
   - Android: ثبّت Android Studio وشغّل محاكياً.
   - iPhone و macOS: تحتاج جهاز Mac عليه Xcode و CocoaPods.
   - Windows: تحتاج Visual Studio مع "Desktop development with C++".

## التشغيل (داخل مجلد المشروع)
    flutter create --platforms=ios,android,windows,macos .
    flutter pub get
    flutter test
    flutter run            # أو: flutter run -d windows / -d macos

على macOS أضف `com.apple.security.network.client` بقيمة true إلى ملفي
`macos/Runner/*.entitlements` حتى تتحمل الخطوط.

## السيرفر
ثبّت Docker Desktop، ثم داخل مجلد `server`: انسخ `.env.example` إلى `.env`،
وغيّر قيمة JWT_SECRET، ثم نفّذ `docker compose up --build`.
العنوان: http://localhost:3000/posts

## ربط التطبيق بالسيرفر
    flutter run --dart-define=API_URL=http://localhost:3000
على محاكي Android استخدم http://10.0.2.2:3000. بدون API_URL يعمل بوضع تجريبي.
لحفظ تسجيل الدخول: على macOS فعّل Keychain Sharing من Xcode،
وعلى Windows أضف مكوّن C++ ATL من Visual Studio Installer.

## إذن الصور
- iPhone: أضف `NSPhotoLibraryUsageDescription` إلى `ios/Runner/Info.plist`.
- macOS: أضف `com.apple.security.files.user-selected.read-only` إلى ملفات entitlements.

## تعديلات المراجعة
تسجيل خروج، حذف حساب بمهلة 14 يوم، نسخ البيانات، ترتيب Rising، كل الـ Ponds في المحرر،
المسودة لا تضيع عند فشل النشر، تأثير العربي على الكلمة كاملة، وطابور البلاغات التجريبي مخفي مع السيرفر.
بعد التحديث أعد تشغيل `docker compose up --build` (أضيف عمود deleteAt).
لم يُشغَّل كود Dart ولا السيرفر مع قاعدة بيانات أثناء المراجعة: نفّذ `flutter analyze` و `flutter test`.

## الدفعة 5
- حذف منشورك أو تعليقك، والإبلاغ عن تعليق (يظهر في صفحة Admin).
- البحث من السيرفر في المنشورات والـ Ponds والمستخدمين، وزر لتحميل المنشورات الأقدم.
- تغيير كلمة المرور يسجل الخروج من الأجهزة الأخرى.
- صفحة Admin تظهر فقط للأدمن (ADMIN_IDS).

بعد التحديث: `docker compose up --build` (أُضيف عمود tokenVersion وعمود deleted وجدول CommentReport).

## الاختبارات
    cd server && npm install && npm test
    # اختبار الـ API كامل، والسيرفر شغال على قاعدة بيانات تجريبية:
    API_URL=http://localhost:3000 node --test test/api.e2e.js

اختبارات السيرفر نجحت (9 + اختبار API كامل على PostgreSQL 16، باستخدام محرك Prisma بديل لأن المحرك الأصلي
لم يمكن تنزيله). كود Dart لم يُترجم: نفّذ `flutter analyze` و `flutter test` قبل أي شيء.

## الدفعة 6
- نسيت كلمة المرور بكود من 6 أرقام (صالح 15 دقيقة، 5 محاولات). بدون SMTP_URL يُطبع الكود في سجل السيرفر.
- تعديل المنشور والتعليق مع بقاء التأثيرات، وعلامة "مُعدّل".
- Crosspost ونسخ نص المنشور.

## الدفعة 7
- إشعار عند الإشارة إليك بـ @username (حتى 5 في المرة)، ويمكن إيقافه من الوارد. المحظورون لا يصلك منهم إشعار.
- لعبة جمع اليراعات إذا طال التحميل أكثر من 3 ثوانٍ.

## الدفعة 8
- تأكيد الإيميل بكود بعد التسجيل (يمكن تخطيه) ومن الإعدادات. REQUIRE_VERIFIED_EMAIL=1 يمنع النشر والتعليق قبل التأكيد.
- فُحص كود Dart بـ `dart analyze` (Flutter 3.41.9) بدون أخطاء. لم يتم build ولا تشغيل على جهاز.

## الدفعة 9
- مسودات كاملة على الجهاز (حتى 20): النص والتأثيرات والملصق والشارة والرابط والاستطلاع والصور، وتُحذف المسودة بعد نشرها.
- إخفاء المنشور محفوظ على الحساب، مع صفحة لإظهاره مرة أخرى.
- صفحتا القواعد والخصوصية (مسودة: راجعها قانونياً قبل النشر). ضع بريد الدعم بـ --dart-define=SUPPORT_EMAIL=...

## الدفعة 11
- يراعات عند الجائزة، ومشاهد Bloop (تائه، بركة متجمدة، ماسورة)، ودرج الملصقات: الأخيرة ومعاينة بالضغط المطول.
- لم تُترجم: نفّذ flutter analyze و flutter test.

## الدفعة 10
- تأثيرات حرف بحرف للإنجليزي (Wave و Shake و Fire)، و Glitch متحرك، و Spoiler بفقاعات، وأسماء التأثيرات بالعربي، وشريط متحرك للاستطلاع.
- لم تُترجم هذه التعديلات: نفّذ flutter analyze و flutter test.

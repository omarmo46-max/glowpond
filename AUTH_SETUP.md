# تشغيل تسجيل الدخول

السيرفر: انسخ `server/.env.example` إلى `server/.env` ثم `docker compose up --build`.
المشروع: `flutter create --org com.yourname --platforms=ios,android,macos,windows .` (المعرّف يبقى `com.yourname.glowpond`).

## الإيميل
1. اعمل حساب في أي خدمة SMTP (مثل Brevo أو Resend).
2. في `.env`: `SMTP_URL=smtp://USER:PASS@HOST:587` و `MAIL_FROM=` إيميل موثّق عندهم.

## Google (Android و iOS و macOS)
1. console.cloud.google.com: مشروع جديد، ثم OAuth consent screen.
2. اعمل OAuth Client ID من نوع **Web**، وآخر **Android** (اسم الحزمة و SHA-1 من `cd android && ./gradlew signingReport`)، وآخر **iOS** (Bundle ID).
3. `.env`: `GOOGLE_CLIENT_IDS=WEB_ID,IOS_ID`
4. تشغيل: `flutter run --dart-define=API_URL=... --dart-define=GOOGLE_SERVER_CLIENT_ID=WEB_ID`
5. iOS و macOS: أضف `--dart-define=GOOGLE_CLIENT_ID=IOS_ID`، وفي `Info.plist` أضف URL scheme بقيمة الـ Reversed client ID.

## Apple (iOS و macOS، ويحتاج Apple Developer مدفوع)
1. developer.apple.com: في App ID فعّل **Sign in with Apple**.
2. Xcode: Runner ثم Signing & Capabilities ثم أضف **Sign in with Apple**.
3. `.env`: `APPLE_CLIENT_IDS=com.yourname.glowpond`

## ربط الحسابات
لو الإيميل واحد، جوجل وآبل يدخلان على نفس الحساب. إيميل Apple المخفي يعمل حساباً منفصلاً.

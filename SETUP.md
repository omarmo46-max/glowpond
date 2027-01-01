# تجهيز Glowpond للتشغيل

## التشغيل
1. في `server`: انسخ `.env.example` إلى `.env` ثم `docker compose up --build`.
2. في جذر المشروع: `flutter create --platforms=ios,android,windows,macos .` ثم `flutter pub get`.
3. `flutter run --dart-define=API_URL=http://localhost:3000`
4. راجع أذونات كل منصة في README.md.

## مفاتيح الكود بتاعها موجود (حطها في server/.env)
| المفتاح | تجيبه منين |
|---|---|
| JWT_SECRET (إجباري) | نص عشوائي 32 حرف أو أكتر: `openssl rand -hex 32` |
| TOTP_KEY | `openssl rand -hex 32` ولا تغيّره بعد كده |
| ADMIN_IDS | id حسابك من قاعدة البيانات |
| SMTP_URL و MAIL_FROM | أي خدمة إيميل بتدعم SMTP |
| ANTHROPIC_API_KEY | console.anthropic.com |
| S3_BUCKET وباقي مفاتيح S3 | Amazon S3 أو Cloudflare R2 |

## حسابات الكود بتاعها لسه مش موجود (المفتاح لوحده مش هيشغلها)
| الميزة | الحساب المطلوب |
|---|---|
| تسجيل Google | Google Cloud Console (OAuth client) |
| تسجيل Apple و APNs | Apple Developer |
| إشعارات Android | Firebase |
| Captcha | Cloudflare Turnstile أو hCaptcha |
| Deep links و Passkeys | دومين باسمك |

## كود ناقص من غير مفاتيح
Meilisearch، البث الصوتي، شخصيات Rive، تحسين رسم الملصقات، مراجعة الموبايل والكمبيوتر والأداء.

## مؤجل للآخر
المتجر (ومتجر المبدعين)، الاشتراك، المدفوعات، الإعلانات.

## لوحة الويب والصلاحيات
- على Render أضف `ADMIN_EMAIL` و `ADMIN_PASSWORD` (12 حرف على الأقل) وحساب المالك يتعمل تلقائي. لا تكتبهم في المستودع.
- الأدوار: مالك، أدمن، مشرف، دعم. المالك بس هو اللي يغيّر الأدوار من تبويب المستخدمين.
- فعّل GitHub Pages من Settings > Pages > Source: GitHub Actions.
- `TRUST_PROXY=1` على Render (موجود في render.yaml).
- تنبيه: قرص Render المجاني مؤقت، الصور المرفوعة بتضيع مع إعادة التشغيل. استخدم تخزين S3 (متغيراته في الكود).

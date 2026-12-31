"""Adds the native settings the app needs. Run after `flutter create`; safe to run again."""
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else '.')


def edit(path, change):
    text = path.read_text(encoding='utf-8')
    new = change(text)
    if new != text:
        path.write_text(new, encoding='utf-8')
        print('updated', path)


def manifest(text):
    for name in ('INTERNET', 'USE_BIOMETRIC', 'ACCESS_COARSE_LOCATION'):
        line = f'<uses-permission android:name="android.permission.{name}"/>'
        if f'android.permission.{name}"' not in text:
            text = text.replace('<application', f'{line}\n    <application', 1)
    if 'android:scheme="glowpond"' not in text:
        links = ('<intent-filter>\n'
                 '                <action android:name="android.intent.action.VIEW"/>\n'
                 '                <category android:name="android.intent.category.DEFAULT"/>\n'
                 '                <category android:name="android.intent.category.BROWSABLE"/>\n'
                 '                <data android:scheme="glowpond"/>\n'
                 '            </intent-filter>\n        ')
        text = text.replace('</activity>', f'    {links}</activity>', 1)
    return text


def plist(text):
    extra = ''
    for key, why in (('NSFaceIDUsageDescription', 'Unlock the app with your face.'),
                     ('NSLocationWhenInUseUsageDescription', 'Send your location in a chat when you choose to.')):
        if key not in text:
            extra += f'\t<key>{key}</key>\n\t<string>{why}</string>\n'
    if '<string>glowpond</string>' not in text:
        extra += ('\t<key>CFBundleURLTypes</key>\n\t<array>\n\t\t<dict>\n\t\t\t<key>CFBundleURLSchemes</key>\n'
                  '\t\t\t<array>\n\t\t\t\t<string>glowpond</string>\n\t\t\t</array>\n\t\t</dict>\n\t</array>\n')
    head, end, tail = text.rpartition('</dict>')
    return head + extra + end + tail


android = root / 'android/app/src/main'
if (android / 'AndroidManifest.xml').exists():
    edit(android / 'AndroidManifest.xml', manifest)
    for activity in android.rglob('MainActivity.kt'):
        # The fingerprint prompt needs a FragmentActivity.
        edit(activity, lambda s: re.sub(r'\bFlutterActivity\b', 'FlutterFragmentActivity', s))
ios = root / 'ios/Runner/Info.plist'
if ios.exists():
    edit(ios, plist)

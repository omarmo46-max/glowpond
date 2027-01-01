"""Adds the native settings the app needs. Run after `flutter create`; safe to run again."""
import pathlib
import re
import shutil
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


# --- alternate app icons ----------------------------------------------------
ICONS = ('night', 'sunrise', 'ocean', 'sleepy', 'party', 'gold')
ART = pathlib.Path(__file__).resolve().parent / 'app_icons'
LAUNCHER = re.compile(r'\s*<intent-filter>(?:(?!</intent-filter>).)*?android\.intent\.category\.LAUNCHER.*?</intent-filter>', re.S)


def icon_aliases(text):
    """The launcher entry moves from the activity to one alias per icon."""
    if '.IconDefault' in text:
        return text
    current = re.search(r'<application[^>]*?android:icon="([^"]+)"', text, re.S).group(1)
    label = re.search(r'<application[^>]*?android:label="([^"]+)"', text, re.S).group(1)
    aliases = ''
    for name, icon, on in [('Default', current, 'true')] + [(n.title(), f'@drawable/app_icon_{n}', 'false') for n in ICONS]:
        aliases += (f'        <activity-alias android:name=".Icon{name}" android:targetActivity=".MainActivity"\n'
                    f'            android:enabled="{on}" android:exported="true" android:icon="{icon}" android:label="{label}">\n'
                    '            <intent-filter>\n'
                    '                <action android:name="android.intent.action.MAIN"/>\n'
                    '                <category android:name="android.intent.category.LAUNCHER"/>\n'
                    '            </intent-filter>\n'
                    '        </activity-alias>\n')
    text = LAUNCHER.sub('', text, count=1)
    return text.replace('</application>', aliases + '    </application>', 1)


def main_activity(text):
    if 'glowpond/icon' in text:
        return text
    package = re.search(r'^package .+$', text, re.M).group(0)
    names = ', '.join(f'"{n}"' for n in ('default',) + ICONS)
    return package + '''

import android.content.ComponentName
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val icons = listOf(''' + names + ''')

    private fun alias(icon: String) = ComponentName(
        packageName, MainActivity::class.java.`package`!!.name + ".Icon" + icon.replaceFirstChar { it.uppercase() })

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "glowpond/icon").setMethodCallHandler { call, result ->
            when (call.method) {
                "get" -> result.success(icons.firstOrNull {
                    packageManager.getComponentEnabledSetting(alias(it)) == PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                } ?: "default")
                "set" -> {
                    val wanted = call.arguments as? String
                    if (wanted == null || wanted !in icons) {
                        result.error("bad_icon", "Unknown icon", null)
                    } else {
                        // The new one is switched on first, so there is always a launcher entry.
                        for (icon in listOf(wanted) + (icons - wanted)) {
                            packageManager.setComponentEnabledSetting(
                                alias(icon),
                                if (icon == wanted) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                                else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                                PackageManager.DONT_KILL_APP)
                        }
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
'''


def app_delegate(text):
    if 'glowpond/icon' in text:
        return text
    return re.sub(r'^([ \t]*)GeneratedPluginRegistrant\.register\(with: ([\w.]+)\)\n', lambda m: m.group(0) + '''\
if let registrar = REGISTRY.registrar(forPlugin: "GlowpondIcon") {
  FlutterMethodChannel(name: "glowpond/icon", binaryMessenger: registrar.messenger())
    .setMethodCallHandler { call, result in
      if call.method == "get" {
        result(UIApplication.shared.alternateIconName?.replacingOccurrences(of: "AppIcon-", with: "") ?? "default")
      } else if call.method == "set", let name = call.arguments as? String {
        UIApplication.shared.setAlternateIconName(name == "default" ? nil : "AppIcon-" + name) { error in
          result(error.map { FlutterError(code: "icon", message: $0.localizedDescription, details: nil) })
        }
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
}
'''.replace('REGISTRY', m.group(2)), text, count=1, flags=re.M)


android = root / 'android/app/src/main'
if (android / 'AndroidManifest.xml').exists():
    edit(android / 'AndroidManifest.xml', manifest)
    edit(android / 'AndroidManifest.xml', icon_aliases)
    (android / 'res/drawable-nodpi').mkdir(parents=True, exist_ok=True)
    for n in ICONS:
        shutil.copyfile(ART / f'{n}.png', android / f'res/drawable-nodpi/app_icon_{n}.png')
    for activity in android.rglob('MainActivity.kt'):
        # The fingerprint prompt needs a FragmentActivity.
        edit(activity, lambda s: re.sub(r'\bFlutterActivity\b', 'FlutterFragmentActivity', s))
        edit(activity, main_activity)
ios = root / 'ios/Runner/Info.plist'
if ios.exists():
    edit(ios, plist)
    catalog = root / 'ios/Runner/Assets.xcassets'
    for n in ICONS:
        folder = catalog / f'AppIcon-{n}.appiconset'
        folder.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ART / f'{n}.png', folder / 'icon.png')
        (folder / 'Contents.json').write_text(
            '{"images":[{"filename":"icon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],'
            '"info":{"author":"xcode","version":1}}\n', encoding='utf-8')
    project = root / 'ios/Runner.xcodeproj/project.pbxproj'
    if project.exists():
        key = 'ASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS'
        edit(project, lambda s: s if key in s else re.sub(
            r'^([ \t]*)ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;\n',
            lambda m: m.group(0) + f'{m.group(1)}{key} = YES;\n', s, flags=re.M))
    delegate = root / 'ios/Runner/AppDelegate.swift'
    if delegate.exists():
        edit(delegate, app_delegate)

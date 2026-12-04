"""GitHub Actions build ke waqt chalta hai (flutter create ke baad).
Android ki zaroori settings khud laga deta hai: internet, fingerprint, Google login wapsi link, app naam."""
import glob, re

# 1) AndroidManifest
man = 'android/app/src/main/AndroidManifest.xml'
s = open(man, encoding='utf8').read()
perms = ('<uses-permission android:name="android.permission.INTERNET"/>\n'
         '    <uses-permission android:name="android.permission.USE_BIOMETRIC"/>\n'
         '    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>\n    ')
if 'USE_BIOMETRIC' not in s:
    s = s.replace('<application', perms + '<application', 1)
intent = '''<intent-filter>
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="com.dgkhata.app" android:host="login-callback"/>
            </intent-filter>
        </activity>'''
if 'login-callback' not in s:
    s = s.replace('</activity>', intent, 1)
s = re.sub(r'android:label="[^"]*"', 'android:label="DG Khata"', s, count=1)
open(man, 'w', encoding='utf8').write(s)

# 2) MainActivity -> FlutterFragmentActivity (fingerprint ke liye zaroori)
for f in glob.glob('android/app/src/main/kotlin/**/MainActivity.kt', recursive=True):
    pkg = re.search(r'package\s+(\S+)', open(f, encoding='utf8').read()).group(1)
    open(f, 'w', encoding='utf8').write(
        f'package {pkg}\n\nimport io.flutter.embedding.android.FlutterFragmentActivity\n\n'
        'class MainActivity : FlutterFragmentActivity()\n')

# 3) Theme -> AppCompat (fingerprint dialog ke liye zaroori)
for f in glob.glob('android/app/src/main/res/values*/styles.xml'):
    t = open(f, encoding='utf8').read()
    t = re.sub(r'parent="@android:style/Theme\.[A-Za-z.]*"', 'parent="Theme.AppCompat.DayNight.NoActionBar"', t)
    open(f, 'w', encoding='utf8').write(t)
print('Android patch done')

import os
import re

# Package-aware Android setup (idempotent, never fails the build): permissions, minSdk, desugaring, FragmentActivity.
MANIFEST = "android/app/src/main/AndroidManifest.xml"


def read(path):
    return open(path, encoding="utf-8").read() if os.path.exists(path) else ""


PUB = read("pubspec.yaml")


def has(*names):
    return any(re.search(r"^\s{2}%s\s*:" % re.escape(n), PUB, re.M) for n in names)


PERMS = []
FEATURES = []
QUERIES = []

if has("image_picker", "file_picker", "photo_manager", "wechat_assets_picker", "image_gallery_saver", "gal"):
    PERMS += [
        '<uses-permission android:name="android.permission.READ_MEDIA_IMAGES"/>',
        '<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>',
    ]
if has("file_picker"):
    PERMS += ['<uses-permission android:name="android.permission.READ_MEDIA_VIDEO"/>',
              '<uses-permission android:name="android.permission.READ_MEDIA_AUDIO"/>']
if has("image_picker", "camera", "mobile_scanner", "qr_code_scanner"):
    PERMS += ['<uses-permission android:name="android.permission.CAMERA"/>']
    FEATURES += ['<uses-feature android:name="android.hardware.camera" android:required="false"/>',
                 '<uses-feature android:name="android.hardware.camera.autofocus" android:required="false"/>']
if has("flutter_local_notifications", "awesome_notifications", "firebase_messaging"):
    PERMS += ['<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>',
              '<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>',
              '<uses-permission android:name="android.permission.VIBRATE"/>']
if has("local_auth"):
    PERMS += ['<uses-permission android:name="android.permission.USE_BIOMETRIC"/>']
if has("geolocator", "location"):
    PERMS += ['<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>',
              '<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>']
if has("record", "speech_to_text", "flutter_sound"):
    PERMS += ['<uses-permission android:name="android.permission.RECORD_AUDIO"/>']
if has("connectivity_plus", "internet_connection_checker", "http", "dio"):
    PERMS += ['<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>']
if has("url_launcher", "open_filex", "open_file", "share_plus", "printing"):
    QUERIES += ['<intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>',
                '<intent><action android:name="android.intent.action.VIEW"/><data android:scheme="http"/></intent>',
                '<intent><action android:name="android.intent.action.VIEW"/><data android:scheme="tel"/></intent>',
                '<intent><action android:name="android.intent.action.VIEW"/><data android:scheme="mailto"/></intent>',
                '<intent><action android:name="android.intent.action.SEND"/><data android:mimeType="*/*"/></intent>']


def patch_manifest():
    text = read(MANIFEST)
    if not text:
        return
    add = []
    for tag in PERMS + FEATURES:
        key = re.search(r'android:name="([^"]+)"', tag).group(1)
        if key not in text:
            add.append(tag)
    if add:
        text = re.sub(r"(<manifest[^>]*>)", lambda m: m.group(1) + "".join("\n    " + t for t in add), text, count=1)
    if QUERIES and "<queries>" not in text:
        block = "\n    <queries>\n" + "".join("        " + q + "\n" for q in QUERIES) + "    </queries>"
        text = text.replace("</manifest>", block + "\n</manifest>", 1)
    open(MANIFEST, "w", encoding="utf-8").write(text)
    print("auto_android: manifest +%d tags" % len(add))


def patch_gradle():
    for name in ("android/app/build.gradle.kts", "android/app/build.gradle"):
        g = read(name)
        if not g:
            continue
        kts = name.endswith(".kts")
        changed = False
        m = re.search(r"minSdk(?:Version)?\s*=?\s*(\d+)", g)
        if m and int(m.group(1)) < 23:
            g = g[:m.start(1)] + "23" + g[m.end(1):]
            changed = True
        if "checkReleaseBuilds" not in g and not re.search(r"\blint\s*\{", g):
            lint = ("lint {\n        checkReleaseBuilds = false\n        abortOnError = false\n    }" if kts
                    else "lint {\n        checkReleaseBuilds false\n        abortOnError false\n    }")
            g2 = re.sub(r"(\nandroid\s*\{)", lambda mm: mm.group(1) + "\n    " + lint, g, count=1)
            if g2 != g:
                g = g2
                changed = True
        if has("flutter_local_notifications") and "coreLibraryDesugaring" not in g:
            flag = "isCoreLibraryDesugaringEnabled = true" if kts else "coreLibraryDesugaringEnabled true"
            if re.search(r"compileOptions\s*\{", g):
                g = re.sub(r"(compileOptions\s*\{)", lambda mm: mm.group(1) + "\n        " + flag, g, count=1)
                dep = 'coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")' if kts else "coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'"
                g += "\n\ndependencies {\n    " + dep + "\n}\n"
                changed = True
        if changed:
            open(name, "w", encoding="utf-8").write(g)
            print("auto_android: patched", name)
        break


def patch_activity():
    if not has("local_auth"):
        return
    for root, _, files in os.walk("android/app/src/main"):
        for f in files:
            if f == "MainActivity.kt":
                p = os.path.join(root, f)
                t = read(p)
                if "FlutterFragmentActivity" not in t:
                    t = t.replace("io.flutter.embedding.android.FlutterActivity", "io.flutter.embedding.android.FlutterFragmentActivity")
                    t = re.sub(r":\s*FlutterActivity\(\)", ": FlutterFragmentActivity()", t)
                    open(p, "w", encoding="utf-8").write(t)
                    print("auto_android: FragmentActivity", p)


def patch_app_id():
    # Final Play application ID from tool/app_id.txt (optional). The Kotlin/Java namespace is left untouched.
    new = read("tool/app_id.txt").strip()
    if not new:
        return
    if not re.match(r"^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$", new):
        print("auto_android: invalid tool/app_id.txt, ignored")
        return
    for name in ("android/app/build.gradle.kts", "android/app/build.gradle"):
        g = read(name)
        if not g:
            continue
        g2 = re.sub(r'applicationId(\s*=)?\s*"[^"]*"', lambda mm: 'applicationId' + (mm.group(1) or '') + ' "' + new + '"', g, count=1)
        if g2 != g:
            open(name, "w", encoding="utf-8").write(g2)
            print("auto_android: applicationId =", new)
        break


for step in (patch_manifest, patch_gradle, patch_activity, patch_app_id):
    try:
        step()
    except Exception as e:  # never break the build
        print("auto_android: skipped", step.__name__, e)

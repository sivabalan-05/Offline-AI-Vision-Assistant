"""Create the Android, iPhone and Windows folders and add what our plugins need.

Usage (inside app/, with Flutter installed): python3 tool/setup_platforms.py
It is safe to run again: a change that is already there is skipped.
"""

import shutil
import subprocess
import sys
from pathlib import Path

APP = Path(__file__).resolve().parents[1]

ANDROID_PERMISSIONS = """
    <uses-permission android:name="android.permission.CAMERA"/>
    <uses-permission android:name="android.permission.VIBRATE"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM" android:maxSdkVersion="32"/>
    <uses-permission android:name="android.permission.USE_EXACT_ALARM"/>
"""
# Without these two, reminders are lost when the phone restarts.
ANDROID_RECEIVERS = """        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
"""
# Android hides the speech engine from apps that do not ask for it.
ANDROID_SPEECH = '        <intent><action android:name="android.intent.action.TTS_SERVICE"/></intent>\n'
IOS_CAMERA = """	<key>NSCameraUsageDescription</key>
	<string>The camera is used to read rupee notes. Photos stay on this phone.</string>
"""
NAME = "Vision Assist"


def change(path, old, new):
    """Replace `old` with `new` once. Stops with an error if Flutter's template has changed."""
    file = APP / path
    text = file.read_text(encoding="utf-8")
    if new in text:
        return
    if text.count(old) != 1:
        sys.exit(f"{path}: expected exactly one '{old.strip()}'. Flutter's template has changed, update this script.")
    file.write_text(text.replace(old, new), encoding="utf-8")


def android():
    manifest = "android/app/src/main/AndroidManifest.xml"
    head = '<manifest xmlns:android="http://schemas.android.com/apk/res/android">\n'
    change(manifest, head, head.rstrip() + ANDROID_PERMISSIONS)
    change(manifest, "    </application>\n", ANDROID_RECEIVERS + "    </application>\n")
    change(manifest, "    <queries>\n", "    <queries>\n" + ANDROID_SPEECH)
    change(manifest, 'android:label="vision_assist"', f'android:label="{NAME}"')

    gradle = "android/app/build.gradle.kts"
    # "in" is a special word in Kotlin, so Flutter writes `in` in the Kotlin file. It forgets to take the two marks away again:
    # if it writes this file later, they end up here too, and the build stops. The order is different on each computer.
    file = APP / gradle
    file.write_text(file.read_text(encoding="utf-8").replace("`in`.", "in."), encoding="utf-8")
    change(gradle, "compileSdk = flutter.compileSdkVersion", "compileSdk = 37\n"
           # The scene model is packed as it is: squeezing saves little, and unpacking 279 MB in memory could stop a small phone.
           '    androidResources { noCompress += "gguf" }')
    change(gradle, "    compileOptions {\n", "    compileOptions {\n        isCoreLibraryDesugaringEnabled = true\n")
    change(gradle, 'flutter {\n    source = "../.."\n}\n',
           'flutter {\n    source = "../.."\n}\n\ndependencies {\n'
           '    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n')
    (APP / "android/app/proguard-rules.pro").write_text("-keep class ai.onnxruntime.** { *; }\n", encoding="utf-8")


def iphone():
    change("ios/Runner/Info.plist", "	<key>CFBundleDevelopmentRegion</key>\n",
           IOS_CAMERA + "	<key>CFBundleDevelopmentRegion</key>\n")
    # Show reminders also while the app is open.
    start = "    return super.application(application, didFinishLaunchingWithOptions: launchOptions)\n"
    change("ios/Runner/AppDelegate.swift", start,
           "    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate\n" + start)
    # llama.cpp needs iOS 16.4.
    project = APP / "ios/Runner.xcodeproj/project.pbxproj"
    lines = project.read_text(encoding="utf-8").splitlines(keepends=True)
    project.write_text("".join(
        line.split("=")[0] + "= 16.4;\n" if "IPHONEOS_DEPLOYMENT_TARGET" in line else line for line in lines), encoding="utf-8")


def windows():
    # The name that a screen reader says when the window opens.
    change("windows/runner/main.cpp", 'window.Create(L"vision_assist"', f'window.Create(L"{NAME}"')
    for field in ("FileDescription", "ProductName"):
        change("windows/runner/Runner.rc", f'VALUE "{field}", "vision_assist"', f'VALUE "{field}", "{NAME}"')
    # The sound plugin needs this with new versions of Visual Studio.
    change("windows/CMakeLists.txt", "cmake_minimum_required(VERSION 3.14)", "cmake_minimum_required(VERSION 3.15)")
    change("windows/CMakeLists.txt", "cmake_policy(VERSION 3.14...3.25)", "cmake_policy(VERSION 3.15...3.25)")


if __name__ == "__main__":
    if "--patch-only" not in sys.argv:
        flutter = shutil.which("flutter") or sys.exit("Flutter is not installed, or not in the PATH.")
        subprocess.run([flutter, "create", "--platforms=android,ios,windows", "--org", "in.visionassist",
                        "--project-name", "vision_assist", "."], cwd=APP, check=True)
        (APP / "test/widget_test.dart").unlink(missing_ok=True)  # the sample test of the template
    android()
    iphone()
    windows()
    print("The Android, iPhone and Windows folders are ready.")

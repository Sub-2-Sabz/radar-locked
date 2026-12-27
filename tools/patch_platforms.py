"""Customise the folders made by `flutter create`. Safe to run twice.
Fails loudly if a Flutter template change breaks an assumption."""
import re
import shutil
import sys
from pathlib import Path

APP = Path(__file__).resolve().parents[1] / "app"
BRAND = APP / "assets" / "brand"

PERMISSIONS = [
    "INTERNET", "POST_NOTIFICATIONS", "USE_EXACT_ALARM", "SCHEDULE_EXACT_ALARM",
    "USE_FULL_SCREEN_INTENT", "RECEIVE_BOOT_COMPLETED", "VIBRATE", "SYSTEM_ALERT_WINDOW", "REQUEST_INSTALL_PACKAGES",
]
RECEIVERS = """
        <provider android:name="androidx.core.content.FileProvider"
            android:authorities="${applicationId}.updates"
            android:exported="false"
            android:grantUriPermissions="true">
            <meta-data android:name="android.support.FILE_PROVIDER_PATHS"
                android:resource="@xml/update_paths" />
        </provider>
        <receiver android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED" />
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
            </intent-filter>
        </receiver>
    </application>"""
GRADLE = """
// radar-locked: required by flutter_local_notifications
android {
    compileOptions { isCoreLibraryDesugaringEnabled = true }
}
dependencies {
    implementation("androidx.core:core:1.13.1")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
"""
SIGNING = """
// radar-locked: stable signing key, when CI provides one
if (System.getenv("RL_KEYSTORE") != null) {
    android {
        signingConfigs {
            create("radar") {
                storeFile = file(System.getenv("RL_KEYSTORE"))
                storePassword = System.getenv("RL_KEYSTORE_PASSWORD")
                keyAlias = "radar"
                keyPassword = System.getenv("RL_KEYSTORE_PASSWORD")
            }
        }
        buildTypes { getByName("release") { signingConfig = signingConfigs.getByName("radar") } }
    }
}
"""


def replace(path: Path, pattern: str, new: str, count: int = 1) -> None:
    text = path.read_text(encoding="utf-8")
    text, n = re.subn(pattern, lambda _: new, text, count=count)
    if not n:
        sys.exit(f"patch failed: {pattern!r} not found in {path}")
    path.write_text(text, encoding="utf-8")


def android() -> None:
    main = APP / "android" / "app" / "src" / "main"
    manifest = main / "AndroidManifest.xml"
    if "ScheduledNotificationReceiver" not in manifest.read_text(encoding="utf-8"):
        lines = "".join(f'    <uses-permission android:name="android.permission.{p}" />\n' for p in PERMISSIONS)
        replace(manifest, r"<application", lines + "    <application")
        replace(manifest, r'android:label="[^"]*"', 'android:label="Radar Locked"')
        replace(manifest, r"<activity", '<activity\n            android:showWhenLocked="true"\n            android:turnScreenOn="true"')
        replace(manifest, r"</application>", RECEIVERS.lstrip("\n"))
    res = main / "res"
    for density in ("mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi"):
        shutil.copy(BRAND / f"ic_{density}.png", res / f"mipmap-{density}" / "ic_launcher.png")
    (res / "raw").mkdir(exist_ok=True)
    for sound in BRAND.glob("*.wav"):
        shutil.copy(sound, res / "raw" / sound.name)
    (res / "raw" / "keep.xml").write_text(
        '<resources xmlns:tools="http://schemas.android.com/tools" '
        'tools:keep="@raw/*,@mipmap/ic_launcher" />\n', encoding="utf-8")
    overlay()
    (res / "xml").mkdir(exist_ok=True)
    (res / "xml" / "update_paths.xml").write_text(
        '<paths><cache-path name="updates" path="updates/" /></paths>\n', encoding="utf-8")
    gradle = APP / "android" / "app" / "build.gradle.kts"
    text = gradle.read_text(encoding="utf-8")
    if "radar-locked:" not in text:
        gradle.write_text(text + GRADLE + SIGNING, encoding="utf-8")


def overlay() -> None:
    """Swap in our MainActivity: the floating countdown and the update installer."""
    found = list((APP / "android" / "app" / "src" / "main").rglob("MainActivity.kt"))
    if len(found) != 1:
        sys.exit("patch failed: expected exactly one MainActivity.kt")
    package = re.search(r"^package\s+(\S+)", found[0].read_text(encoding="utf-8"), re.M)
    if not package:
        sys.exit("patch failed: MainActivity.kt has no package line")
    template = (Path(__file__).parent / "android" / "MainActivity.kt").read_text(encoding="utf-8")
    found[0].write_text(template.replace("__PACKAGE__", package.group(1)), encoding="utf-8")


def windows() -> None:
    shutil.copy(BRAND / "icon.ico", APP / "windows" / "runner" / "resources" / "app_icon.ico")
    replace(APP / "windows" / "runner" / "main.cpp", r'L"radar_locked"', 'L"Radar Locked"')


def linux() -> None:
    runner = APP / "linux" / "runner" / "my_application.cc"
    if not runner.exists():
        runner = APP / "linux" / "my_application.cc"
    text = runner.read_text(encoding="utf-8")
    runner.write_text(text.replace('"radar_locked"', '"Radar Locked"'), encoding="utf-8")


if __name__ == "__main__":
    {"android": android, "windows": windows, "linux": linux}[sys.argv[1]]()

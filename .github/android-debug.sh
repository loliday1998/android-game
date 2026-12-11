#!/usr/bin/env bash
set -euo pipefail

: "${ANDROID_HOME:?}" "${JAVA_HOME:?}" "${XDG_CONFIG_HOME:?}" "${XDG_DATA_HOME:?}"
tools="$ANDROID_HOME/build-tools/36.0.0"
apk=build/android-game-debug.apk
mkdir -p build "$XDG_CONFIG_HOME/godot" "$XDG_DATA_HOME/godot/keystores"
store="$XDG_DATA_HOME/godot/keystores/debug.keystore"
if [[ ! -f "$store" ]]; then
  "$JAVA_HOME/bin/keytool" -genkeypair -keystore "$store" -storepass android -keypass android \
    -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Android Debug,O=Android,C=US"
fi
settings="$XDG_CONFIG_HOME/godot/editor_settings-4.7.tres"
cat > "$settings" <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME"
export/android/debug_keystore = "$store"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
SETTINGS

godot --headless --import 2>&1 | tee build/import.log
if grep -E 'SCRIPT ERROR:|^ERROR:' build/import.log; then exit 1; fi
godot --headless --export-debug "Android Debug" "$apk" 2>&1 | tee build/export.log
if grep -E 'SCRIPT ERROR:|^ERROR:' build/export.log; then exit 1; fi
"$tools/apksigner" verify --verbose "$apk"
"$tools/aapt" dump xmltree "$apk" AndroidManifest.xml > build/manifest.txt
grep -F 'package="com.loliday1998.androidgame"' build/manifest.txt
grep -E 'android:screenOrientation.*\)0x0$' build/manifest.txt
grep -E 'android:debuggable.*\)0xffffffff$' build/manifest.txt
python3 .github/verify-apk.py "$apk"
sha256sum "$apk"

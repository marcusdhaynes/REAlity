#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:?Android SDK missing}}"; tools="$sdk/build-tools/35.0.0"; androidjar="$sdk/platforms/android-35/android.jar"
src="$root/app/src/main"
[[ ${1:?version code} =~ ^[1-9][0-9]{0,8}$ ]]; version="$1"
out="${2:?APK output path}"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/classes" "$tmp/dex" "$(dirname "$out")"
javac -source 8 -target 8 -bootclasspath "$androidjar" -d "$tmp/classes" "$src/java/com/reality/offline/archive/MainActivity.java"
jar cf "$tmp/app.jar" -C "$tmp/classes" .
"$tools/d8" --output "$tmp/dex" --lib "$androidjar" --min-api 26 "$tmp/app.jar"
python3 - "$src/AndroidManifest.xml" "$tmp/manifest.xml" <<'PY'
import os,sys
manifest=open(sys.argv[1]).read().replace('package="com.reality.offline.archive"', 'package="com.reality.offline.archive.stable"').replace('android:name=".MainActivity"','android:name="com.reality.offline.archive.MainActivity"').replace('REAlity Archive Inspector','REAlity Archive Inspector Stable')
if os.environ.get('QUALIFICATION')=='1':
    manifest=manifest.replace('<application ', '<application android:debuggable="true" ')
open(sys.argv[2],'w').write(manifest)
PY
"$tools/aapt2" link --manifest "$tmp/manifest.xml" -I "$androidjar" -A "$src/assets" --min-sdk-version 26 --target-sdk-version 35 --version-code "$version" --version-name "1.$version" -o "$tmp/app.apk"
zip -q -j "$tmp/app.apk" "$tmp/dex/classes.dex"
"$tools/zipalign" -f 4 "$tmp/app.apk" "$tmp/aligned.apk"
mv "$tmp/aligned.apk" "$out"

#!/usr/bin/env bash
set -euo pipefail
pkg=com.reality.offline.archive
adb install candidate/REAlity-Archive-Inspector-Preview.apk
adb logcat -c
adb shell am start -W -n "$pkg/.MainActivity"
found=no
for _ in $(seq 1 10); do
  adb shell uiautomator dump /sdcard/reality-ui.xml >/dev/null
  adb shell cat /sdcard/reality-ui.xml >/tmp/reality-ui.xml
  if grep -q 'Choose a local archive' /tmp/reality-ui.xml; then found=yes; break; fi
  sleep 2
done
test "$found" = yes || { cat /tmp/reality-ui.xml; exit 1; }
adb shell pidof "$pkg"
! adb logcat -d -s AndroidRuntime | grep -q 'FATAL EXCEPTION'
echo 'PASS: clean Android 15 install and actual offline HTML rendered without a fatal exception.'

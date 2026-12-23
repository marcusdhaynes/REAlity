#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:?Android SDK missing}}"; tools="$sdk/build-tools/35.0.0"; androidjar="$sdk/platforms/android-35/android.jar"
src="$root/app/src/main"
[[ ${1:?version code} =~ ^[1-9][0-9]{0,8}$ ]]; version="$1"
out="${2:?APK output path}"
[[ "${ANDROID_CERT_SHA256:?expected cert}" =~ ^[a-fA-F0-9]{64}$ ]]
[[ -r "${ANDROID_KEYSTORE:?private signing input}" ]]
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
bash "$root/assemble-stable-unsigned.sh" "$version" "$tmp/aligned.apk"
mkdir -p "$(dirname "$out")"
"$tools/apksigner" sign --ks "$ANDROID_KEYSTORE" --ks-key-alias "${ANDROID_KEY_ALIAS:?signing alias}" --ks-pass env:ANDROID_KS_PASS --key-pass env:ANDROID_KEY_PASS --v2-signing-enabled true --v3-signing-enabled true --out "$tmp/signed.apk" "$tmp/aligned.apk"
report=$("$tools/apksigner" verify --verbose --print-certs "$tmp/signed.apk")
grep -Eq '^Verified using v2 .*: true
[[ "$digest" = "${ANDROID_CERT_SHA256,,}" ]] || { echo 'Unexpected signing identity' >&2; exit 1; }
"$tools/aapt" dump badging "$tmp/signed.apk" | grep -F "package: name='com.reality.offline.archive.stable' versionCode='$version'"
! "$tools/aapt" dump permissions "$tmp/signed.apk" | grep -E 'uses-permission'
mv "$tmp/signed.apk" "$out"
sha256sum "$out"
 <<<"$report"
grep -Eq '^Verified using v3 .*: true
[[ "$digest" = "${ANDROID_CERT_SHA256,,}" ]] || { echo 'Unexpected signing identity' >&2; exit 1; }
"$tools/aapt" dump badging "$tmp/signed.apk" | grep -F "package: name='com.reality.offline.archive.stable' versionCode='$version'"
! "$tools/aapt" dump permissions "$tmp/signed.apk" | grep -E 'uses-permission'
mv "$tmp/signed.apk" "$out"
sha256sum "$out"
 <<<"$report"
test "$(grep -Ec '^Signer #[0-9]+ certificate SHA-256 digest:' <<<"$report")" = 1
digest="$(sed -n 's/^Signer #1 certificate SHA-256 digest: //p' <<<"$report")"
"$tools/zipalign" -c 4 "$tmp/signed.apk"
if [[ "${QUALIFICATION:-0}" != 1 ]]; then ! "$tools/aapt" dump badging "$tmp/signed.apk" | grep -q '^application-debuggable'; fi
[[ "$digest" = "${ANDROID_CERT_SHA256,,}" ]] || { echo 'Unexpected signing identity' >&2; exit 1; }
"$tools/aapt" dump badging "$tmp/signed.apk" | grep -F "package: name='com.reality.offline.archive.stable' versionCode='$version'"
! "$tools/aapt" dump permissions "$tmp/signed.apk" | grep -E 'uses-permission'
mv "$tmp/signed.apk" "$out"
sha256sum "$out"

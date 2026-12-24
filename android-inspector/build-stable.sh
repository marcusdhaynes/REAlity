#!/usr/bin/env bash
set -euo pipefail
umask 077
root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$root/signing-policy.sh"
sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:?Android SDK missing}}"; tools="$sdk/build-tools/35.0.0"
package=com.reality.offline.archive.stable
version="${1:?version code}"; out="${2:?APK output path}"
[[ ! -e "$out" && ! -L "$out" ]]
[[ "${ANDROID_CERT_SHA256:?expected public cert}" =~ ^[a-f0-9]{64}$ ]]
[[ "$ANDROID_CERT_SHA256" != a2ca815e6c67f30cea9259b659709112c20a7b3ae41d3e967216dbea72384b6e ]]
tmp="$(mktemp -d)"; trap 'rm -rf -- "$tmp"' EXIT
if [[ "${QUALIFICATION:-0}" == 1 ]]; then
  # Isolated lab mode retains the earlier disposable-key test contract only.
  [[ "$version" =~ ^[1-9][0-9]{0,8}$ ]]
  [[ -r "${ANDROID_KEYSTORE:?local disposable laboratory signer}" ]]
  key="$ANDROID_KEYSTORE"
  bash "$root/assemble-stable-unsigned.sh" "$version" "$tmp/aligned.apk"
  input="$tmp/aligned.apk"
  check_unsigned "$input" "$version" "$package" 1
  debug_allowed=1
else
  [[ "${GITHUB_REPOSITORY:-}" == marcusdhaynes/REAlity ]]
  [[ "${GITHUB_REF:-}" == refs/heads/main || "${GITHUB_REF:-}" == refs/heads/verify/android-owner-custody-qualification-20261224 ]]
  [[ "${GITHUB_REF_PROTECTED:-}" == true ]]
  [[ "${GITHUB_SHA:-}" =~ ^[a-f0-9]{40}$ && "${OWNER_APPROVED_SOURCE_SHA:-}" == "$GITHUB_SHA" ]]
  check_version "$version" "${LAST_PUBLISHED_VERSION_CODE:?verified public watermark}"
  # The production signer never assembles new executable code while holding credentials.
  input=signing-input/Android-unsigned.apk
  [[ -f signing-input/source-sha && ! -L signing-input/source-sha ]]
  [[ "$(cat signing-input/source-sha)" == "$GITHUB_SHA" ]]
  [[ "${SIGNING_INPUT_SHA256:-}" =~ ^[a-f0-9]{64}$ ]]
  [[ "$(sha256sum "$input" | cut -d' ' -f1)" == "$SIGNING_INPUT_SHA256" ]]
  check_unsigned "$input" "$version" "$package"
  [[ -n "${ANDROID_KEYSTORE_B64:-}" ]]
  key="$tmp/app.p12"
  printf '%s' "$ANDROID_KEYSTORE_B64" | base64 --decode > "$key"
  unset ANDROID_KEYSTORE_B64
  debug_allowed=0
fi
"$tools/apksigner" sign --ks "$key" --ks-key-alias "${ANDROID_KEY_ALIAS:?signing alias}" --ks-pass env:ANDROID_KS_PASS --key-pass env:ANDROID_KEY_PASS --v2-signing-enabled true --v3-signing-enabled true --out "$tmp/signed.apk" "$input"
check_signed "$tmp/signed.apk" "$version" "$package" "$ANDROID_CERT_SHA256" "$debug_allowed"
if [[ "$debug_allowed" == 0 ]]; then rm -f -- "$key"; fi
mkdir -p "$(dirname "$out")"
mv "$tmp/signed.apk" "$out"
sha256sum "$out"
echo "Held candidate only; no release publication."

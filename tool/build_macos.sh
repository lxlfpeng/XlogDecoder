#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(dart tool/version.dart)
name="XlogDecoder-${version%+*}-macos-universal.dmg"
app="$PWD/build/macos/Build/Products/Release/XlogDecoder.app"

flutter build macos --release

check_app() {
  local contents="$1/Contents" binary arch
  [[ "$(plutil -extract CFBundleShortVersionString raw "$contents/Info.plist")" == "${version%+*}" ]]
  [[ "$(plutil -extract CFBundleVersion raw "$contents/Info.plist")" == "${version#*+}" ]]
  codesign --verify --deep --strict "$1"
  for binary in "$contents/MacOS/XlogDecoder" "$contents/MacOS/xlog-decoder" "$contents/Frameworks/App.framework/App"; do
    [[ -x "$binary" ]]
    for arch in arm64 x86_64; do
      lipo -archs "$binary" | grep -qw "$arch" || { echo "Missing $arch in $binary" >&2; return 1; }
    done
  done
}
check_app "$app"

venv="$PWD/build/dmg-venv"
[[ -x "$venv/bin/python" ]] || python3 -m venv "$venv"
"$venv/bin/python" -m pip install --disable-pip-version-check -q dmgbuild==1.6.5

mkdir -p release_app
stage=$(mktemp -d "$PWD/build/dmg.XXXXXXXX")
mount="$stage/volume"
detach_volume() {
  # Spotlight may briefly hold files open just after attachment.
  local attempt
  for attempt in 1 2 3 4 5; do
    if hdiutil detach "$mount"; then return 0; fi
    sleep "$attempt"
  done
  return 1
}
cleanup() {
  if [[ -d "$mount" ]]; then
    detach_volume || return 1
  fi
  rm -rf "$stage"
}
trap cleanup EXIT
"$venv/bin/dmgbuild" -s macos/packaging/dmg/settings.py -D app="$app" \
  -D background="$PWD/macos/packaging/dmg/background.png" XlogDecoder "$stage/$name"
hdiutil verify "$stage/$name"
hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$stage/$name"
[[ "$(readlink "$mount/Applications")" == /Applications ]]
check_app "$mount/XlogDecoder.app"
detach_volume
mv "$stage/$name" release_app/
cd release_app
shasum -a 256 "$name" | tee "$name.sha256"

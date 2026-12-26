#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

godot=${GODOT:-godot}
app="Cat Runaway Sound.app"
archive=Cat-Runaway-macOS.zip
work=$(mktemp -d "${TMPDIR:-/tmp}/cat-runaway.XXXXXXXX")
trap 'rm -rf "$work"' EXIT

# Godot can log script errors even when the process exits successfully.
run_godot() {
  "$godot" --headless --log-file "$work/godot.log" "$@" 2>&1 | tee "$work/output.log"
  if grep -Eq '^(SCRIPT )?ERROR:' "$work/output.log"; then
    exit 1
  fi
}

run_godot --import
run_godot --script tests/play.gd
grep -Eq '^CHECKS [1-9][0-9]* FAILURES 0$' "$work/output.log"
run_godot --script tests/sound.gd
grep -q '^SOUND FAILURES 0$' "$work/output.log"
run_godot --export-release macOS "$work/$app"

ditto -c -k --keepParent "$work/$app" "$work/$archive"
ditto -x -k "$work/$archive" "$work/verify"
bundle="$work/verify/$app"
codesign --verify --deep --strict "$bundle"
plist="$bundle/Contents/Info.plist"
version=$(plutil -extract CFBundleShortVersionString raw "$plist")
executable=$(plutil -extract CFBundleExecutable raw "$plist")
test -x "$bundle/Contents/MacOS/$executable"
test -s "$bundle/Contents/Resources/$executable.pck"
lipo "$bundle/Contents/MacOS/$executable" -verify_arch arm64
if [[ "${GITHUB_EVENT_NAME:-}" == push ]]; then
  # macOSのbash 3.2では [[ ]] の失敗がset -eの対象外
  test "v$version" = "$GITHUB_REF_NAME"
  test "$(plutil -extract CFBundleVersion raw "$plist")" = "$version"
fi

mkdir -p dist
mv "$work/$archive" "dist/$archive"
cd dist
shasum -a 256 "$archive" > "$archive.sha256"
shasum -a 256 -c "$archive.sha256"
echo "macOS v$version"

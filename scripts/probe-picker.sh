#!/bin/sh
# A07 only. Builds a disposable signed bundle, opens synthetic windows and runs the founder-operated picker check.
# `--build-only` compiles and verifies the bundle without opening anything.
set -eu

if [ "$(uname -s)" != Darwin ] || [ "$(uname -m)" != arm64 ]; then
    echo 'The picker probe requires macOS on Apple silicon.' >&2
    exit 1
fi
case "${1-}" in
    ''|--build-only) ;;
    *) echo 'Usage: sh scripts/probe-picker.sh [--build-only]' >&2; exit 2 ;;
esac

cd "$(dirname "$0")/.."
identifier=$(plutil -extract CFBundleIdentifier raw apps/Oncepath/Info.plist)
work=$(mktemp -d "${TMPDIR:-/tmp}/oncepath-a07.XXXXXX")
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM

# Anything the app itself leaves behind would be named after its identifier.
traces() {
    for place in Caches 'Application Support' 'Saved Application State' Preferences HTTPStorages WebKit Containers Logs; do
        find "$HOME/Library/$place" -maxdepth 1 -name "$identifier*" 2>/dev/null || true
    done | sort
}

bundle="$work/OncepathProbe.app"
mkdir -p "$bundle/Contents/MacOS" "$work/windows"
install -m 0644 apps/Oncepath/Info.plist "$bundle/Contents/Info.plist"
plutil -replace CFBundleExecutable -string PickerProbe "$bundle/Contents/Info.plist"
swiftc -swift-version 6 -warnings-as-errors -parse-as-library -target arm64-apple-macos26.0 \
    Tests/spikes/PickerProbe.swift -o "$bundle/Contents/MacOS/PickerProbe"
codesign --force --sign - --timestamp=none "$bundle"
codesign --verify --strict "$bundle"
echo "os_build=$(sw_vers -buildVersion)"
echo 'probe_bundle_signed=yes'
if [ "${1-}" = --build-only ]; then
    exit 0
fi

if pgrep -x TextEdit >/dev/null || pgrep -x Preview >/dev/null; then
    echo 'Quit TextEdit and Preview first, so that only synthetic windows are open.' >&2
    exit 1
fi

: > "$work/windows/synthetic.txt"
python3 -I - "$work/windows/synthetic.png" <<'PY'
import struct, sys, zlib
w, h = 800, 600
def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
rows = (b"\0" + b"\x00\xff\xff" * w) * h
with open(sys.argv[1], "wb") as out:
    out.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
              + chunk(b"sRGB", b"\0") + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))
PY

before=$(traces)
open -a TextEdit "$work/windows/synthetic.txt" --args -ApplePersistenceIgnoreState YES
open -a Preview "$work/windows/synthetic.png" --args -ApplePersistenceIgnoreState YES
open "$work/windows"
sleep 2
: > "$work/outcomes"
open -n -W --stdout "$work/outcomes" "$bundle"

# Only known yes/no lines may reach the terminal.
grep -E '^[a-z_]+=(yes|no)$' "$work/outcomes" || true
if [ "$(traces)" = "$before" ]; then
    echo 'app_files_left_behind=no'
else
    echo 'app_files_left_behind=yes'
fi
if [ "$(find "$work/windows" -type f ! -name .DS_Store | wc -l | tr -d ' ')" = 2 ]; then
    echo 'extra_fixture_files=no'
else
    echo 'extra_fixture_files=yes'
fi
grep -qx 'session_completed=yes' "$work/outcomes"

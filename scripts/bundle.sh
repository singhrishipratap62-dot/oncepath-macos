#!/bin/sh
set -eu

if [ "$(uname -s)" != Darwin ] || [ "$(uname -m)" != arm64 ]; then
    echo 'Building the local Oncepath app requires macOS on Apple silicon.' >&2
    exit 1
fi

cd "$(dirname "$0")/.."
plist=apps/Oncepath/Info.plist
build_dir="$PWD/build"
bundle="$build_dir/Oncepath.app"
mkdir -p "$build_dir"

lock="$build_dir/.oncepath-bundle.lock"
if ! mkdir "$lock"; then
    echo 'Could not lock the Oncepath bundle build directory.' >&2
    exit 1
fi

cleanup() {
    if [ -d "$lock/previous.app" ] && [ ! -e "$bundle" ]; then
        if ! mv "$lock/previous.app" "$bundle"; then
            echo "Could not restore the prior bundle from $lock/previous.app." >&2
            return 1
        fi
    fi
    rm -rf "$lock"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

plutil -lint "$plist"
swift build --configuration release --product Oncepath
bin_dir=$(swift build --configuration release --show-bin-path)
executable="$bin_dir/Oncepath"
if [ "$(lipo -archs "$executable")" != arm64 ]; then
    echo 'The Oncepath release executable must be arm64.' >&2
    exit 1
fi

staged="$lock/Oncepath.app"
mkdir -p "$staged/Contents/MacOS"
install -m 0644 "$plist" "$staged/Contents/Info.plist"
install -m 0755 "$executable" "$staged/Contents/MacOS/Oncepath"
codesign --force --sign - --timestamp=none "$staged"
codesign --verify --strict --verbose=2 "$staged"

if [ -L "$bundle" ] || { [ -e "$bundle" ] && [ ! -d "$bundle" ]; }; then
    echo "Cannot replace $bundle because it is not a regular app directory." >&2
    exit 1
fi
if [ -d "$bundle" ]; then
    mv "$bundle" "$lock/previous.app"
fi
mv "$staged" "$bundle"
echo 'Built build/Oncepath.app'

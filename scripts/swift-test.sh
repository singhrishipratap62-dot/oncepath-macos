#!/bin/sh
set -eu
dev=$(xcode-select -p)
if [ -d "$dev/Library/Developer/Frameworks/Testing.framework" ] &&
   [ -f "$dev/Library/Developer/usr/lib/lib_TestingInterop.dylib" ]; then
    frameworks="$dev/Library/Developer/Frameworks"
    exec swift test --enable-swift-testing --disable-xctest \
        -Xswiftc -F -Xswiftc "$frameworks" \
        -Xlinker -rpath -Xlinker "$frameworks" \
        -Xlinker -rpath -Xlinker "$dev/Library/Developer/usr/lib" "$@"
fi
exec swift test "$@"

#!/bin/zsh
# Runs all tests. The block test opens a small dummy window a few times and takes about 40 seconds.
set -euo pipefail
cd "${0:A:h}"
swift test --scratch-path .build/tests
swift build
.build/debug/Fokus --self-test
dummy="$PWD/.build/Dummy.app"
mkdir -p "$dummy/Contents/MacOS"
cp .build/debug/DummyApp "$dummy/Contents/MacOS/DummyApp"
cat > "$dummy/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.fokus.dummy</string>
<key>CFBundleExecutable</key><string>DummyApp</string>
<key>CFBundleName</key><string>Dummy</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
P
codesign --force --sign - "$dummy"
.build/debug/BlockTest "$dummy"

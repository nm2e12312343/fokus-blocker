#!/bin/zsh
# Builds Fokus.app, signs it locally and installs it to ~/Applications.
set -euo pipefail
cd "${0:A:h}"
target="$HOME/Applications/Fokus.app"
swift build -c release --product Fokus --scratch-path .build/release-build
app=".build/Fokus.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$HOME/Applications"
cp .build/release-build/release/Fokus "$app/Contents/MacOS/Fokus"
cp Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
# A running session is saved on quit and continues in the new version.
was_running=false
if pgrep -xq Fokus; then
  was_running=true
  osascript -e 'quit app id "local.fokus.app"'
  for _ in {1..20}; do pgrep -xq Fokus || break; sleep 0.25; done
  if pgrep -xq Fokus; then echo "Fokus did not quit."; exit 1; fi
fi
rm -rf "$target"
mv "$app" "$target"
echo "Installed: $target"
if $was_running; then open "$target"; fi

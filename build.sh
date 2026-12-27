#!/bin/zsh
# Builds Fokus.app, signs it locally and installs it to ~/Applications.
set -euo pipefail
cd "${0:A:h}"
target="$HOME/Applications/Fokus.app"
swift build -c release --product Fokus --scratch-path .build/release-build
app=".build/Fokus.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$HOME/Applications"
cp .build/release-build/release/Fokus "$app/Contents/MacOS/Fokus"
cp Info.plist "$app/Contents/Info.plist"
cp Assets/Fokus.icns "$app/Contents/Resources/Fokus.icns"
codesign --force --sign - "$app"
# A running session is saved on quit and continues in the new version.
was_running=false
# Matches only the installed app, not a test build with the same name.
running() { pgrep -fq "^$target/Contents/MacOS/Fokus"; }
if running; then
  was_running=true
  osascript -e 'quit app id "local.fokus.app"'
  for _ in {1..20}; do running || break; sleep 0.25; done
  if running; then echo "Fokus did not quit."; exit 1; fi
fi
rm -rf "$target"
mv "$app" "$target"
echo "Installed: $target"
if $was_running; then open "$target"; fi

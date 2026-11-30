#!/bin/zsh
# Builds a Release copy of Markdown Studio and installs it in /Applications.
# Run again after making changes to update the installed app.
set -euo pipefail

# Building as root would leave build/ owned by root; the script asks for sudo itself only when it's needed.
if [[ $EUID -eq 0 ]]; then
  echo "Run ./install.sh without sudo; it asks for your password only if it needs it to update /Applications." >&2
  exit 1
fi

cd "$(dirname "$0")"
APP_NAME="MarkdownStudio.app"
DESTINATION="/Applications/$APP_NAME"

echo "Building Release…"
xcodebuild -project MarkdownStudio.xcodeproj -scheme MarkdownStudio -configuration Release \
  -derivedDataPath build -quiet build

if pgrep -xq MarkdownStudio; then
  echo "Quitting the running app…"
  osascript -e 'quit app id "com.example.MarkdownStudio"' || true
  sleep 1
fi

# Only the copy into /Applications uses sudo, and only when this account can't replace the app itself.
SUDO=()
if [[ ! -w /Applications || ( -e "$DESTINATION" && ! -O "$DESTINATION" ) ]]; then
  echo "Administrator access is needed to update $DESTINATION."
  SUDO=(sudo)
fi

echo "Installing to $DESTINATION…"
$SUDO rm -rf "$DESTINATION"
$SUDO ditto "build/Build/Products/Release/$APP_NAME" "$DESTINATION"

# Make Finder and Launch Services pick up the new copy and its icon.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DESTINATION"

echo "Done. Open Markdown Studio from Applications, Launchpad or Spotlight."

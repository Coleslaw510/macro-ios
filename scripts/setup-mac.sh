#!/usr/bin/env bash
# Generates the Xcode project and opens it. Safe to re-run.
set -euo pipefail

cd "$(dirname "$0")/.."

if ! xcode-select -p >/dev/null 2>&1; then
  echo "Xcode isn't installed. Get it from the App Store, open it once, then re-run this."
  exit 1
fi

echo "Xcode: $(xcodebuild -version | head -1)"

if ! command -v xcodegen >/dev/null 2>&1; then
  if command -v brew >/dev/null 2>&1; then
    echo "Installing XcodeGen with Homebrew…"
    HOMEBREW_NO_AUTO_UPDATE=1 brew install xcodegen
  else
    echo "Homebrew not found."
    echo "Either install Homebrew (https://brew.sh) or grab XcodeGen from"
    echo "https://github.com/yonaskolb/XcodeGen/releases, then re-run this script."
    exit 1
  fi
fi

xcodegen generate

cat <<'TXT'

Project generated. In Xcode, four things:

1. Macro target      → Signing & Capabilities → Team = your name (Personal Team)
2. MacroWatch target → Signing & Capabilities → Team = same
3. On the iPhone: Settings → Privacy & Security → Developer Mode → on, then reboot
4. On the Watch:  Settings → Privacy & Security → Developer Mode
   (if the toggle is missing, connect the watch to this Mac with Xcode open once)

Then pick your iPhone as the run destination and press Run. The watch app
installs alongside it. If it doesn't appear, choose the MacroWatch scheme with
the watch as the destination and Run that.

Free Apple ID: repeat once every 7 days.
TXT

open Macro.xcodeproj

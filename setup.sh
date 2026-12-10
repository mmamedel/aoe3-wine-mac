#!/bin/zsh
# One-time setup on a new Mac. Run it from this folder:   ./setup.sh
#
#  - Release download (engine already included): creates the Windows drive, installs Steam,
#    and adds "Steam (Wine)" and "Age of Empires III" to /Applications. No extra tools needed.
#  - Source checkout (no engine yet): also downloads Gcenx's Wine and builds our patched files.
#    That needs Xcode Command Line Tools and Docker, plus a DXMT build (see README).
set -eu
H="${0:A:h}"; cd "$H"
WINEVER=11.23
say() { print -P "%B==> $*%b"; }

[[ $(uname -m) == arm64 ]] && ! /usr/bin/pgrep -q oahd && {
  say "Installing Rosetta (Apple's Intel translator; Wine needs it)"; softwareupdate --install-rosetta --agree-to-license; }

# Downloaded files are quarantined by macOS, and Wine's files aren't signed by a registered developer.
say "Unblocking this folder for macOS"
xattr -dr com.apple.quarantine "$H" 2>/dev/null || true

E="$H/engine-devel11"
if [[ ! -f "$E/.aoe3-patched" ]]; then
  if [[ ! -d "$E" ]]; then
    say "Downloading Gcenx Wine $WINEVER"
    mkdir -p downloads "$E"
    curl -fL -o downloads/wine-devel-$WINEVER-macos-x64.tar.xz \
      https://github.com/Gcenx/macOS_Wine_builds/releases/download/$WINEVER/wine-devel-$WINEVER-macos-x64.tar.xz
    tar -xJf downloads/wine-devel-$WINEVER-macos-x64.tar.xz -C "$E"
    xattr -dr com.apple.quarantine "$E" 2>/dev/null || true
  fi
  [[ -d renderer/dxmt-crossover26 || -n "${DXMT_DIR:-}" ]] || {
    print "No DXMT build found. Copy renderer/ from the release download, or set DXMT_DIR (see README)."; exit 1; }
  command -v docker >/dev/null || { print "Building needs Docker (and Xcode Command Line Tools)."; exit 1; }
  say "Building the patched Wine files (takes a while)"
  patches/rebuild.sh $WINEVER
fi

# Microphone (Steam voice chat): macOS asks on behalf of Wine's own app, Wine Devel.app. It refuses without
# asking unless that app says why it wants the mic and carries a valid (here: local, ad hoc) signature.
A="$E/Wine Devel.app"
/usr/libexec/PlistBuddy -c "Add :NSMicrophoneUsageDescription string Steam voice chat and in-game voice use your microphone." \
  "$A/Contents/Info.plist" 2>/dev/null || true
codesign -f -s - "$A" 2>/dev/null || true

source "$H/env.sh"
mkdir -p logs

if [[ ! -f "$WINEPREFIX/system.reg" ]]; then
  say "Creating the Windows drive (prefix/)"
  wineboot -i >> logs/setup.log 2>&1; wineserver -w
fi

STEAM="$WINEPREFIX/drive_c/Program Files (x86)/Steam/steam.exe"
if [[ ! -f "$STEAM" ]]; then
  say "Installing Steam for Windows"
  mkdir -p downloads
  curl -fL -o downloads/SteamSetup.exe https://cdn.cloudflare.steamstatic.com/client/installer/SteamSetup.exe
  wine downloads/SteamSetup.exe /S >> logs/setup.log 2>&1; wineserver -w
  [[ -f "$STEAM" ]] || { print "Steam didn't install; see logs/setup.log"; exit 1; }
fi

# Launcher icons: taken from this Mac's own installs when present (the logos aren't ours to ship).
mkdir -p icons
[[ -f icons/steam.icns || ! -f /Applications/Steam.app/Contents/Resources/Steam.icns ]] ||
  cp /Applications/Steam.app/Contents/Resources/Steam.icns icons/steam.icns
if [[ -z "${AOE3_NO_LAUNCHERS:-}" ]]; then
  say "Adding the launchers to /Applications"
  ./make-launchers.sh
fi

say "Done. Open 'Steam (Wine)' from Applications, sign in, install Age of Empires III,
then start it with 'Age of Empires III' (or Play in Steam). First Steam start updates itself: give it a few minutes."

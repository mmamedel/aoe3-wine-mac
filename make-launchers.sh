#!/bin/zsh
# Builds the two launchers in /Applications. They only start scripts in this folder, then quit,
# and never show in the Dock (LSUIElement), so the Dock shows just Wine's own Steam / AoE3 icon.
# Re-run after moving this folder. Native Mac Steam owns /Applications/Steam.app, hence "Steam (Wine)".
H="${0:A:h}"
make() { # <app name> <bundle id> <script> <icon>
  local A="/Applications/$1.app"; rm -rf "$A"; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
  [[ -f "$H/icons/$4" ]] && cp "$H/icons/$4" "$A/Contents/Resources/icon.icns"   # icons/ is filled by setup.sh
  printf '#!/bin/zsh\nnohup "%s/%s" </dev/null >/dev/null 2>&1 &\n' "$H" "$3" > "$A/Contents/MacOS/launch"
  chmod +x "$A/Contents/MacOS/launch"
  cat > "$A/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>launch</string>
<key>CFBundleIdentifier</key><string>$2</string>
<key>CFBundleName</key><string>$1</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
<key>NSMicrophoneUsageDescription</key><string>Steam voice chat and in-game voice use your microphone.</string>
</dict></plist>
PL
  codesign -f -s - "$A" 2>/dev/null; touch "$A"; echo "made $A"
}
make "Steam (Wine)" local.aoe3.steam steam.sh steam.icns
make "Age of Empires III" local.aoe3.launcher play.sh aoe3.icns

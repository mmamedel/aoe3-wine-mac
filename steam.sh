#!/bin/zsh
# Start Steam inside the self-contained AoE3 prefix. Logs go to ./logs/steam.log
source "${0:A:h}/env.sh"
mkdir -p "$AOE3_HOME/logs"
# Clear leftovers: Wine processes of THIS prefix whose wineserver already died (after a crash or a
# forced quit). An orphaned explorer.exe keeps a dead Steam icon in the Mac menu bar.
# CrossOver's processes use other folders and are never touched.
if ! pgrep -qf "steam\.exe"; then
  wineserver -k 2>/dev/null; wineserver -w 2>/dev/null   # stop this prefix's idle server first
  for p in $(pgrep -f 'C:\\windows\\'); do
    [[ $(ps -o ppid= -p $p | tr -d ' ') == 1 ]] && lsof -p $p 2>/dev/null | grep -q "$WINEPREFIX/" && kill -9 $p
  done 2>/dev/null
fi
# Keep the Wine server up, then report a realistic CPU speed: under Rosetta Wine measures
# ~1000 MHz, and AoE3 then shows a "below minimum specs" dialog on every start.
wineserver -p60
for i in {0..$(( $(sysctl -n hw.ncpu) - 1 ))}; do
  wine reg add "HKLM\\HARDWARE\\DESCRIPTION\\System\\CentralProcessor\\$i" /v '~MHz' /t REG_DWORD /d 3200 /f >/dev/null 2>&1
done
# Steam's web views (Chromium) sometimes crash a renderer under Wine; Steam restarts it, but
# Wine would pop up a "Program Error" dialog each time. Hide that dialog.
wine reg add 'HKCU\Software\Wine\WineDbg' /v ShowCrashDialog /t REG_DWORD /d 0 /f >/dev/null 2>&1
# Don't even start winedbg (it shows up in the Dock): point the crash debugger at a program that
# doesn't exist, so a crashing helper just exits. The crash is still logged in logs/steam.log.
for k in 'HKLM\Software\Microsoft\Windows NT\CurrentVersion\AeDebug' \
         'HKLM\Software\Wow6432Node\Microsoft\Windows NT\CurrentVersion\AeDebug'; do
  wine reg add "$k" /v Debugger /t REG_SZ /d 'no-debugger.exe' /f >/dev/null 2>&1
done
cd "$WINEPREFIX/drive_c/Program Files (x86)/Steam"
exec wine steam.exe "$@" >> "$AOE3_HOME/logs/steam.log" 2>&1

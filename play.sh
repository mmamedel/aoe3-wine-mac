#!/bin/zsh
# Start AoE3: launches Steam in the AoE3 prefix if needed, waits for sign-in, then starts the game.
H="${0:A:h}"
source "$H/env.sh"
LOG="$WINEPREFIX/drive_c/Program Files (x86)/Steam/logs/connection_log.txt"
if ! pgrep -f 'C:\\Program Files \(x86\)\\Steam\\steam.exe' >/dev/null; then
  since=$(date '+%Y-%m-%d %H:%M:%S')
  nohup "$H/steam.sh" >/dev/null 2>&1 &   # visible, so Steam pop-ups before launch can be clicked
  # wait up to 3 minutes for "Logged On" newer than our start
  for i in {1..90}; do
    sleep 2
    last=$(grep 'Logged On' "$LOG" 2>/dev/null | tail -1 | cut -c2-20)
    [[ -n "$last" && ! "$last" < "$since" ]] && break
  done
fi
cd "$WINEPREFIX/drive_c/Program Files (x86)/Steam"
wine steam.exe -applaunch 933110 >> "$AOE3_HOME/logs/launch.log" 2>&1

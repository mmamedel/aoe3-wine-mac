# Source this (zsh): everything for AoE3 lives under the folder this file is in.
export AOE3_HOME="${${(%):-%x}:A:h}"
# Engine: Gcenx Wine 11.23 (plain) with our patched ntdll.so (see README: syscall-trap GSBASE fix + \??\GLOBALROOT paths).
export ENGINE="$AOE3_HOME/engine-devel11/Wine Devel.app/Contents/Resources/wine"
export PATH="$ENGINE/bin:$PATH"
export WINEPREFIX="$AOE3_HOME/prefix"
export WINEMSYNC=1
export WINEDEBUG=${WINEDEBUG:--all}
# Let Rosetta expose AVX/AVX2 to Windows programs (CrossOver does this too).
export ROSETTA_ADVERTISE_AVX=1
# Stop Wine creating Mac menu/app shortcuts and file associations outside this folder.
export WINEDLLOVERRIDES="winemenubuilder.exe=d"
# Graphics: DXMT (DirectX 11 -> Metal) is installed inside the engine by patches/rebuild.sh.
# Steam's browser (steamwebhelper.exe) gets these extra Chromium flags from our patched kernelbase.dll.
# Without --in-process-gpu Chromium paints from another process and the window stays black on macOS.
# --use-cmd-decoder=passthrough: a voice chat asks for a GL context; without it Chromium falls back to a
# decoder Steam's build leaves out and the whole browser aborts (FATAL gles2_cmd_decoder.cc).
export WINE_STEAMWEBHELPER_ARGS="--in-process-gpu --no-sandbox --disable-gpu --disable-gpu-compositing --disable-software-rasterizer --use-cmd-decoder=passthrough"

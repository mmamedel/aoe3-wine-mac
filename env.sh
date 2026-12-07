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
# --use-angle=d3d11: Chromium's GL runs on Direct3D 11, which DXMT turns into Metal (as CrossOver does with
# D3DMetal). Turning GL off instead (--disable-gpu) made canvases, WebGL and voice calls abort the whole
# browser (FATAL gles2_cmd_decoder.cc "Validating command decoder is not supported").
# --disable-gpu-compositing: the page is still composited in software (GPU compositing needs cross-process
# drawing that upstream winemac lacks).
export WINE_STEAMWEBHELPER_ARGS="--in-process-gpu --no-sandbox --use-angle=d3d11 --disable-gpu-compositing"

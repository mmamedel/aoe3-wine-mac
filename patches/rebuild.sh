#!/bin/zsh
# Rebuild our patched Wine files for a Gcenx "wine-devel" engine and install them: ntdll.so and
# winemac.so (Mac side, Xcode clang; bison 3 runs in Docker), gdi32.dll and kernelbase.dll
# (Windows side, MinGW in Docker). Then install DXMT into the engine.
#
#   patches/rebuild.sh 11.23            # must match the engine's Wine version
#
# Afterwards: source env.sh && wineboot -u, then start Steam with steam.sh.
set -euo pipefail
VER=${1:?usage: rebuild.sh <wine-version, e.g. 11.23>}
HOME_DIR="${0:A:h:h}"
BUILD="$HOME_DIR/build"
ENGINE="$HOME_DIR/engine-devel11/Wine Devel.app/Contents/Resources/wine"
DOCKER=$(command -v docker)   # resolve before PATH is narrowed below
mkdir -p "$BUILD" && cd "$BUILD"

# 1. Source + patch
MAJOR=${VER%%.*}
[[ -f wine-$VER.tar.xz ]] || curl -fsSL -o wine-$VER.tar.xz https://dl.winehq.org/wine/source/$MAJOR.x/wine-$VER.tar.xz
rm -rf wine-$VER && tar -xJf wine-$VER.tar.xz
cd wine-$VER
patch -p1 < "$HOME_DIR/patches/aoe3-wine-11.23.patch"

# 2. configure: we only build Mac-side .so files, so skip the Windows cross-compiler checks
python3 -I - configure <<'EOF'
import re,sys
p=sys.argv[1]; s=open(p).read()
s=re.sub(r'as_fn_error \$\? "The --without-mingw option is not supported on [^"]*" "\$LINENO" 5', ': # no mingw needed', s)
s=re.sub(r'e\) as_fn_error \$\? "\$wine_arch PE compiler not found\.\nPlease install mingw-w64, clang/llvm-dlltool/lld, or llvm-mingw\.\$mingw_notice" "\$LINENO" 5 ;;', 'e) : ;;', s)
open(p,'w').write(s)
EOF
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
arch -x86_64 ./configure --enable-win64 wine_cv_recent_bison=yes --without-mingw --without-x \
  --without-freetype --without-gnutls --without-sdl --without-vulkan --without-gstreamer --without-cups \
  --without-sane --without-gphoto --without-krb5 --without-netapi --without-pcap --without-usb --without-v4l2 \
  --without-pulse --without-alsa --without-oss --without-opencl --without-capi --without-dbus --without-inotify \
  --without-pcsclite --without-ffmpeg CC="clang -arch x86_64" CFLAGS="-O2 -mmacosx-version-min=10.15" \
  LDFLAGS="-mmacosx-version-min=10.15" > ../configure.log

# 3. bison 3 parsers via Docker (macOS ships bison 2.3)
"$DOCKER" run --rm -v "$PWD":/w -w /w debian:stable-slim sh -c 'apt-get update -qq >/dev/null && apt-get install -y -qq bison >/dev/null &&
  for y in tools/widl/parser tools/wrc/parser tools/wrc/ppy tools/wmc/mcy; do bison -o $y.tab.c --defines=$y.tab.h $y.y; done &&
  bison -o tools/widl/ppy.tab.c --defines=tools/widl/ppy.tab.h tools/wrc/ppy.y'
touch tools/*/*.tab.[ch]

# 4. build just the two files
arch -x86_64 make -j10 dlls/ntdll/ntdll.so dlls/winemac.drv/winemac.so > ../make.log

# 4b. gdi32.dll (Windows side) in a Linux container with MinGW: exports the
#     D3DKMT*ProcessSchedulingPriorityClass functions Steam's 32-bit SteamService.dll
#     imports (without them Wine aborts the service when a game starts and Steam dies).
cd "$BUILD" && rm -rf pe-src && mkdir pe-src && tar -xJf wine-$VER.tar.xz -C pe-src
(cd pe-src/wine-$VER && patch -p1 < "$HOME_DIR/patches/aoe3-wine-11.23-gdi32.patch" &&
  patch -p1 < "$HOME_DIR/patches/aoe3-wine-11.23-kernelbase.patch")
"$DOCKER" run --rm -v "$BUILD/pe-src":/w -w /w/wine-$VER debian:stable-slim sh -c '
  apt-get update -qq >/dev/null && apt-get install -y -qq gcc make flex bison gcc-mingw-w64-x86-64 gcc-mingw-w64-i686 >/dev/null 2>&1 &&
  ./configure --enable-archs=i386,x86_64 --without-x --without-freetype --without-gnutls --without-wayland --without-vulkan \
    --without-gstreamer --without-pulse --without-alsa --without-dbus --without-sdl --without-cups --without-usb --without-udev \
    --without-unwind --without-pcap --without-krb5 --without-netapi --without-v4l2 --without-capi --without-sane --without-gphoto \
    --without-opencl --without-pcsclite --without-ffmpeg --without-fontconfig --without-xinerama > /w/pe-configure.log 2>&1 &&
  make -j8 dlls/gdi32/x86_64-windows/gdi32.dll dlls/gdi32/i386-windows/gdi32.dll \
    dlls/kernelbase/x86_64-windows/kernelbase.dll dlls/kernelbase/i386-windows/kernelbase.dll > /w/pe-make.log 2>&1 &&
  for d in gdi32 kernelbase; do x86_64-w64-mingw32-strip dlls/$d/x86_64-windows/$d.dll && i686-w64-mingw32-strip dlls/$d/i386-windows/$d.dll; done'
cd "$BUILD/wine-$VER"

# 5. install (originals kept as *.gcenx-orig)
U="$ENGINE/lib/wine/x86_64-unix"
for f in ntdll.so winemac.so; do
  [[ -e "$U/$f.gcenx-orig" ]] || cp "$U/$f" "$U/$f.gcenx-orig"
done
cp dlls/ntdll/ntdll.so dlls/winemac.drv/winemac.so "$U/"
codesign -s - -f "$U/ntdll.so" "$U/winemac.so"
# gdi32: SteamService.dll imports. kernelbase: adds --in-process-gpu etc. to Steam's browser
# (steamwebhelper.exe), whose window is black otherwise; flags come from WINE_STEAMWEBHELPER_ARGS.
for a in x86_64-windows i386-windows; do for d in gdi32 kernelbase; do
  G="$ENGINE/lib/wine/$a/$d.dll"
  [[ -e "$G.gcenx-orig" ]] || cp "$G" "$G.gcenx-orig"
  cp "$BUILD/pe-src/wine-$VER/dlls/$d/$a/$d.dll" "$G"
done; done

# 6. DXMT (DirectX 11 -> Metal), installed engine-wide. Default: the build copied from CrossOver 26 into
#    renderer/, which draws AoE3's menus correctly (official v0.80 and the 2026-12-03 dev build cut
#    buttons off). Override with DXMT_DIR=<folder with x86_64-windows/ i386-windows/ x86_64-unix/>.
#    (AoE3-only installs don't work: the game's DirectX 11 check uses the engine's d3d11 and fails.)
S=${DXMT_DIR:-$HOME_DIR/renderer/dxmt-crossover26}
W="$ENGINE/lib/wine"
for a in x86_64-windows i386-windows x86_64-unix; do
  for f in "$S/$a"/*; do
    b=${f:t}
    [[ -e "$W/$a/$b" && ! -e "$W/$a/$b.wine-orig" ]] && cp "$W/$a/$b" "$W/$a/$b.wine-orig"
    cp "$f" "$W/$a/$b"
  done
done
codesign -s - -f "$W/x86_64-unix/winemetal.so"
# Microphone: macOS asks on behalf of Wine Devel.app, and refuses without asking unless the app has a
# usage string and a valid signature. Replacing files above breaks the signature, so sign it again.
A="$HOME_DIR/engine-devel11/Wine Devel.app"
/usr/libexec/PlistBuddy -c "Add :NSMicrophoneUsageDescription string Steam voice chat and in-game voice use your microphone." \
  "$A/Contents/Info.plist" 2>/dev/null || true
codesign -f -s - "$A"
touch "$HOME_DIR/engine-devel11/.aoe3-patched"   # setup.sh checks this
echo "Done: patched Wine $VER + DXMT from $S installed in $ENGINE"

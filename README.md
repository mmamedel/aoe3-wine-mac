# Age of Empires III: Definitive Edition on a Mac, with free Wine

Runs the **Steam (Windows) version of Age of Empires III: Definitive Edition** on an
Apple Silicon Mac with free, open-source Wine — no CrossOver, no Windows. It's a
patched [Gcenx Wine 11.23](https://github.com/Gcenx/macOS_Wine_builds) build plus
[DXMT](https://github.com/3Shain/dxmt) (DirectX 11 → Metal), and a few scripts.

Unofficial, made by a player for friends. Not affiliated with Microsoft, Valve,
CodeWeavers or the Wine project. You need your own Steam account and your own copy of
the game.

Everything lives in one folder. The only things placed outside it are two small
launchers in /Applications. Wine's menu/file-association builder is disabled in `env.sh`.

## Requirements

- An Apple Silicon Mac (M1 or newer). Tested on macOS 27.2; older versions haven't been tried.
- Rosetta 2 (`setup.sh` installs it if it's missing).
- About 1 GB for the engine plus about 50 GB for Steam and the game.

## Install (ready-built download)

1. Download `aoe3-wine-mac-*.zip` from the
   [latest release](https://github.com/mmamedel/aoe3-wine-mac/releases/latest) and unzip it,
   for example into `~/Games/`. You get a folder called `aoe3-wine-mac`.
2. Open Terminal and run:

   ```bash
   cd ~/Games/aoe3-wine-mac && ./setup.sh
   ```

   If macOS refuses to run it ("cannot be opened" or "unidentified developer"), run
   `xattr -dr com.apple.quarantine ~/Games/aoe3-wine-mac` once, then try again.

   It creates the Windows drive (`prefix/`), installs Steam for Windows and adds two
   apps to /Applications: **Steam (Wine)** and **Age of Empires III**.
3. Open **Steam (Wine)**. The first start updates Steam, which takes a few minutes.
   Sign in, and install Age of Empires III: Definitive Edition.
4. In Steam, go to **Settings > In Game** and turn off **the Steam Overlay**.
5. Play: open **Age of Empires III** from /Applications, or press Play in Steam.

## Build from source (instead of the download)

This repository has no binaries: just our Wine patches and the scripts. `setup.sh` in a
fresh clone downloads Gcenx's Wine, then builds and installs our patched files
(`patches/rebuild.sh`). That needs Xcode Command Line Tools and Docker.

The one part you can't build here is DXMT: the build that draws AoE3's menus correctly is
the one shipped with CrossOver 26 (the official DXMT releases cut off menu buttons; see
Graphics below). Put `renderer/dxmt-crossover26/` from the release download into your clone,
or point `DXMT_DIR` at another DXMT build. DXMT is LGPL; its source is at
https://github.com/3Shain/dxmt and in CodeWeavers' CrossOver source download.

## Play

- **Age of Empires III** (in /Applications) starts Steam if it isn't running, waits for
  sign-in, then launches the game.
- **Steam (Wine)** opens Steam alone. It isn't called Steam.app because the Mac
  version of Steam uses that name.
- Both launchers only start `play.sh` / `steam.sh` in this folder and quit at once, hidden
  from the Dock. If you move the folder, run `./make-launchers.sh` again.
- From a terminal: `./play.sh`, or `./steam.sh` for Steam alone.
- Quit Steam with **Steam > Exit** (not Restart), and wait for it to close
  before starting it again. Don't run Mac Steam or CrossOver's Steam with the same
  account at the same time ("Session Replaced").
- If Steam's Store tab is blank, click **Library**.
- Voice chat: the first time, macOS asks whether **Wine Devel** may use the microphone; allow it and
  restart Steam. If the level meter stays flat, choose your microphone in Steam's **Settings > Voice**:
  "Default" follows the Mac's default input, and a MacBook's built-in mic is silent with the lid closed.

## Layout

| Path | What |
|---|---|
| `engine-devel11/` | Gcenx's Wine 11.23 build with our rebuilt `ntdll.so`, `winemac.so`, `gdi32.dll`, `kernelbase.dll`, and DXMT (release download, or built by `setup.sh`) |
| `prefix/` | The Windows C: drive: Steam and the game (made by `setup.sh`) |
| `env.sh` | All settings (sourced by every script) |
| `setup.sh` | One-time setup |
| `steam.sh`, `play.sh`, `make-launchers.sh`, `icons/` | Launchers (the apps are built into /Applications) |
| `patches/aoe3-wine-11.23*.patch` | Our Wine source changes (below): main, `-gdi32`, `-kernelbase` |
| `patches/rebuild.sh` | Rebuilds and installs the patched files and DXMT |
| `renderer/dxmt-crossover26/` | The DXMT build that renders AoE3 correctly (from CrossOver 26; release download) |
| `build/`, `downloads/`, `logs/` | Wine source and build output, installers, Wine/Steam output |

## Why stock Wine can't run it, and what we changed

Found on 2026-12-05 by tracing the same game under CrossOver 26 and free Wine.

AoE3's anti-tamper protection makes *direct* Windows system calls and uses
deliberate illegal instructions that its own exception handler deals with.

1. **Wine < 11 numbers system calls differently from Windows.** The game derives
   the numbers from ntdll's exports; Wine 10 gives wrong ones. Wine 11+ matches
   Windows. *(Fixed by using Wine 11.)*
2. **Wine 11 on macOS doesn't restore GSBASE after trapping a direct syscall**
   (`sigsys_handler` calls `init_handler` but never `leave_handler`), so the
   syscall dispatcher reads the thread block from the wrong place and the call
   fails. *(Patched: `dlls/ntdll/unix/signal_x86_64.c`.)*
3. **Wine doesn't understand `\??\GLOBALROOT\??\C:\...` paths**, which the game
   uses to re-open its own files. *(Patched: `dlls/ntdll/unix/file.c`.)*
4. **DXMT (DirectX 11 → Metal) needs hooks into Wine's Mac driver** that only
   CrossOver-derived Wine has. *(Patched: `dlls/winemac.drv/window.c` exports the
   `macdrv_functions` table DXMT looks up, and creates a window view on demand.)*
5. **Wine 11 hides that view whenever it paints the window normally**, which
   left the game black with only the cursor visible. *(Patched:
   `dlls/winemac.drv/surface.c` + `macdrv.h` keep a DXMT view visible.)*
6. **Rosetta rejects writes to x86 code that has already run**, even when the page
   is writable for Windows. The copy protection rewrites its own code when a match
   starts, and Wine turned the rejected write into a crash. *(Patched:
   `dlls/ntdll/unix/virtual.c` retries such writes, at most 16 times per page.)*
7. **Steam's 32-bit `SteamService.dll` imports `D3DKMTSetProcessSchedulingPriorityClass`**,
   which Wine's gdi32 doesn't export, so the service aborted and Steam fell over
   when a game started. *(Patched: `patches/aoe3-wine-11.23-gdi32.patch`; gdi32.dll
   is Windows code, so `rebuild.sh` builds it in a Linux Docker container with MinGW.)*
8. **Steam's window stays black on upstream Wine's Mac driver.** Chromium paints Steam's
   windows from a separate process, and upstream winemac can't show one process's drawing in
   another's window (CrossOver's Wine can). *(Patched: `patches/aoe3-wine-11.23-kernelbase.patch`
   adds `--in-process-gpu` and friends to `steamwebhelper.exe`, as Proton and CrossOver do. The
   flags come from `WINE_STEAMWEBHELPER_ARGS` in `env.sh`, so they can be changed without a rebuild.)*
9. **Steam's browser crashed when Chromium sampled a thread leaving a Wine system call**:
   Wine reported that thread's position on its internal stack, and Chromium copied from there
   into unmapped memory. Before fix 8 this only killed short-lived page processes; with it, it
   killed Steam's main window. *(Patched: `dlls/ntdll/unix/signal_x86_64.c` reports the saved
   Windows-side registers in that case, as Windows would.)*
10. Under Rosetta Wine reports a 1 GHz CPU, which makes the game show a "below
   minimum specs" dialog. `steam.sh` sets the registry `~MHz` to 3200 at start.

11. **Steam's browser crashed at random: at start-up, while the friends list loaded, and on
   joining voice chat.** Turning GL off (`--disable-gpu`) leaves Chromium without a GL context, yet
   its pages still ask for one (canvases, WebGL, WebRTC). It then falls back to a "validating"
   decoder that Steam's build leaves out and aborts (`FATAL gles2_cmd_decoder.cc: Validating
   command decoder is not supported`, logged by Wine as exception 0x80000003). With
   `--in-process-gpu` that abort takes the whole browser down. *(Fixed by doing what CrossOver
   does: GL stays on and runs on Direct3D 11 (`--use-angle=d3d11`), which DXMT turns into Metal.
   Software compositing stays (`--disable-gpu-compositing`).)*
12. **The microphone was silent in Steam voice chat.** macOS asks for the microphone on behalf of
   Wine's own app, `engine-devel11/Wine Devel.app`. Gcenx's build has no microphone usage string and no
   valid signature, so macOS refused without asking, and Wine recorded silence. *(`setup.sh` and
   `patches/rebuild.sh` add `NSMicrophoneUsageDescription` to that app and sign it locally (ad hoc).
   macOS then asks once for "Wine Devel"; click Allow, then restart Steam.)*

Also: `ROSETTA_ADVERTISE_AVX=1` (in `env.sh`, as CrossOver does), and the Steam
**in-game overlay** is turned off (Steam was shutting itself down with "stalled
cross-thread pipe"). Steam's browser draws through DXMT
(`--use-angle=d3d11`, set through `WINE_STEAMWEBHELPER_ARGS`); the Steam GPU setting no longer matters.

### Graphics

- DXMT from `renderer/dxmt-crossover26/` draws everything correctly. It is installed into the
  engine. Installing it for AoE3 only (copies next to the exe) doesn't work: the game's DirectX 11
  check then gets Wine's own d3d11 and shows "does not meet min specs".
- The official DXMT v0.80 release and the 2026-12-03 development build both
  cut off the menu buttons, so don't swap to those without checking the menu.
- DXVK (DirectX → Vulkan → MoltenVK) does not work with this Wine build
  ("VK_KHR_surface not supported").
- Apple's D3DMetal needs CrossOver-derived Wine.

## Known quirks

- `steam.sh` hides Wine's "Program Error" crash dialog
  (`HKCU\Software\Wine\WineDbg\ShowCrashDialog=0`) and stops Wine from starting
  `winedbg` at all (AeDebug `Debugger` = a program that doesn't exist), so no debugger
  shows in the Dock. Steam's browser crashes once or twice at every start and Steam
  restarts it. If Steam windows vanish, check `logs/steam.log` for "Unhandled".
  To get winedbg back: set AeDebug `Debugger` to `winedbg --auto %ld %ld`.
- Wine's server can die on an internal check while Steam lists network connections
  (`Assertion failed ... enum_tcp_connections`). Steam then hangs: run `wineserver -k` (after
  `source env.sh`) and start it again.
- Steam sometimes shows a pop-up before launching the game ("ShowInterstitials"
  in `prefix/.../Steam/logs/console_log.txt`); `play.sh` starts Steam visibly so
  it can be clicked.

## Updating Wine

1. Download a newer `wine-devel-<ver>-macos-x64.tar.xz` from
   https://github.com/Gcenx/macOS_Wine_builds/releases and unpack it in place of
   `engine-devel11/` (keep the old folder until the new one works).
2. Run `patches/rebuild.sh <ver>`. It downloads that Wine version's source,
   applies the patch, builds `ntdll.so` and `winemac.so`, and installs them
   plus DXMT. If the patch no longer applies, upstream may have fixed some of
   it: check before forcing anything.
3. `source env.sh && wineboot -u`, then `./play.sh`.

Building needs Xcode Command Line Tools and Docker (bison 3, and MinGW for the Windows DLLs).
Originals are kept as `*.gcenx-orig` / `*.wine-orig` next to the replaced files.

## macOS 28

macOS 28 (late 2027) drops Rosetta, and this engine is Intel-only. Don't
upgrade until a free ARM64 Wine (Wine 12+ with FEX) exists and runs Steam and
AoE3.

## Licences

Wine and DXMT are free software under the GNU LGPL 2.1 or later. Our changes to Wine are
in `patches/`; the Wine source is at https://dl.winehq.org/wine/source/ and Gcenx's builds at
https://github.com/Gcenx/macOS_Wine_builds. The scripts in this repository are MIT licensed
(`LICENSE`). Age of Empires is a trademark of Microsoft; Steam is a trademark of Valve.

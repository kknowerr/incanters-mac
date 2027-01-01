# Incanters on Apple silicon

These scripts run the Windows build of Incanters locally through Wine and a patched MoltenVK. The patches affect the Vulkan-to-Metal translation layer. Sindruid’s launcher handles game downloads, updates and account access.

Tested on a MacBook Pro with an M1 Pro, macOS 27.3, Rosetta, Wine Devel 11.23 and Incanters 0.5.50.

## Start the game on a configured Mac

| Command | What opens |
| --- | --- |
| `./scripts/launch` | The official Sindruid launcher using its standard `--play` option. Select Incanters and use Play when available. |
| `./scripts/launch-direct` | The current installed game build, read from the launcher's `state.cfg`. Useful for graphics tests. The game showed **Signed out** in this mode, even with a signed-in launcher. |

Run `./scripts/make-shortcuts.sh` to create **Incanters.app** and **Incanters Direct.app** in `.build/`. Move either to your user Applications folder if desired. The shortcuts use the same installation paths as the scripts and a generic icon. Keep your existing shortcuts if already installed.

## Rebuild on a fresh Mac

Use an Apple silicon Mac with Rosetta, Apple’s Command Line Tools, Git and CMake. Run these commands at the repository root. Build in a fresh checkout so the patches are applied once.

1. Run `./scripts/rebuild.sh`. It fetches MoltenVK 1.4.2 and the three pinned dependencies, checks those revisions against upstream, applies both patches, builds the x86-64 library and runs four compute-pipeline checks. Run `./tests/check.sh` to repeat the checks. Build products stay in `.build/`.
2. Download [Wine Devel 11.23](https://github.com/Gcenx/macOS_Wine_builds/releases/tag/11.23) for macOS x64. The tested archive is `wine-devel-11.23-macos-x64.tar.xz`, SHA-256 `65b8b5c9a3efce2c9048e3f1210d2e16800266fd641b4ed608a74332fad23a40`.
3. Get the [official Sindruid installer](https://incanters.net/). With both downloads in your Downloads folder, run the following in a fresh shell for a new installation.

```bash
set -eu
umask 077
root="$HOME/Library/Application Support/Incanters"
archive="$HOME/Downloads/wine-devel-11.23-macos-x64.tar.xz"
setup="$HOME/Downloads/SindruidLauncherSetup.exe"
test -f "$setup"
test -d .build/MoltenVK-Incanters
echo "65b8b5c9a3efce2c9048e3f1210d2e16800266fd641b4ed608a74332fad23a40  $archive" | shasum -a 256 -c -
mkdir "$root"
tar -xf "$archive" -C "$root"
cp -R .build/MoltenVK-Incanters "$root/"
export PATH="$root/Wine Devel.app/Contents/Resources/wine/bin:$PATH"
export WINEPREFIX="$root/Bottle"
export WINEDLLOVERRIDES="winemenubuilder.exe=d"
export VK_DRIVER_FILES="$root/MoltenVK-Incanters/MoltenVK_icd.json"
export VK_ICD_FILENAMES="$VK_DRIVER_FILES"
wineboot -i
wine "$setup"
```

4. Sign in privately in the launcher and install Incanters. Use **Verify files** there to check the game installation. Future starts use the commands or shortcuts above.

The installation directory contains the Wine prefix, including private account state. Keep that entire directory outside the repository.

## What the fixes address

- **Shader compilation**. The Metal shader for `shrink` used an undeclared `gl_WorkGroupSize`. The [SPIRV-Cross change](https://github.com/KhronosGroup/SPIRV-Cross/pull/2808) was adapted to the version pinned by MoltenVK 1.4.2. The small SPIR-V fixtures in `tests/` are synthetic. To regenerate them, run `make_shader.py` inside that folder with the Khronos SPIR-V core grammar JSON alongside it.
- **Frozen frames**. The Metal completion handler in `MVKCommandEncoder::finishQueries()` could run after its query pool was released. The [upstream MoltenVK fix](https://github.com/KhronosGroup/MoltenVK/pull/2839) keeps it alive through completion.

After both changes, a menu test rendered 13,320 frames. A second test opened Skins → Player and returned to the menu. Initial graphics compilation could still take several seconds. The launcher retained sign-in and confirmed beta registration. In-game account handoff, matchmaking and match performance were unverified while the beta countdown was active.

The repository contains no game binaries, account data, recordings, launcher artwork or Wine distribution. The upstream licenses for the two patches are in `licenses/`.

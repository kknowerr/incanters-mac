# Incanters on Mac and Linux

Run Sindruid’s Windows game locally through Wine. The Mac version uses a patched MoltenVK driver to render through Metal. The Linux version uses the system Vulkan driver. These are community compatibility scripts. The [official Sindruid launcher](https://incanters.net/) provides the game, updates, sign-in and access to online services.

**For normal play, start through Sindruid.** Select Incanters and click **Play** when available. A direct start can show **Signed out** even when the launcher has a valid session.

Run the commands below from the repository root.

| Platform | Check installation | Play | Signed-out graphics test |
| --- | --- | --- | --- |
| Apple silicon | `./scripts/check-mac` | `./scripts/launch` | `./scripts/launch-direct` |
| x86-64 Linux | `./linux/incanters doctor` | `./linux/incanters play` | `./linux/incanters direct` |

## Linux setup

Use a graphical desktop on a 64-bit Intel or AMD machine with Bash, current 64-bit Wine including `wineboot`, and a working Vulkan GPU driver. Install `vulkan-tools` for diagnostics. On Debian the relevant packages include `wine`, `wine64` and `vulkan-tools`. The correct Vulkan driver depends on your graphics card. Run as your regular user.

1. Download [SindruidLauncherSetup.exe](https://launcher.sindruid.com/SindruidLauncherSetup.exe) from the official site.
2. Start the installer. Substitute your actual download path if needed.

   ```bash
   ./linux/incanters install "$HOME/Downloads/SindruidLauncherSetup.exe"
   ```

3. Sign in privately and install Incanters from the launcher. After installation, close the launcher and run the following.

   ```bash
   ./linux/incanters doctor
   ./linux/incanters play
   ```

The Linux script uses `$XDG_DATA_HOME/incanters/prefix` or `~/.local/share/incanters/prefix` by default. It ignores an inherited `WINEPREFIX`. Keep the same Linux user and data directory between starts. Use the same Wine installation for setup and play.

If the check only finds a CPU device such as llvmpipe, run `vulkaninfo --summary` and check that your graphics driver exposes a hardware GPU. A successful check means the system can see a Vulkan GPU and the expected files exist. It cannot predict frame rate or server access. If Play is unavailable, check the official launcher's update status and beta schedule.

## Apple silicon setup

On an already configured Mac, open **Incanters.app** or use `./scripts/launch`. The Mac check runs an x86-64 process through Rosetta, checks Wine and the signed graphics library, and compares installed game files with the launcher’s local manifest.

For a new installation, use an Apple silicon Mac with Rosetta, Apple’s Command Line Tools, Git and CMake. Start in a fresh checkout.

1. Run `./scripts/rebuild.sh`. It fetches MoltenVK 1.4.2 and three pinned dependencies, checks the revisions, applies two patches, builds an x86-64 library and runs four compute shader tests. Build products stay in `.build/`. Repeat the tests with `./tests/check.sh`.
2. Place [Wine Devel 11.23](https://github.com/Gcenx/macOS_Wine_builds/releases/tag/11.23) (`wine-devel-11.23-macos-x64.tar.xz`) and the [official Sindruid installer](https://launcher.sindruid.com/SindruidLauncherSetup.exe) in your Downloads folder.
3. Run `./scripts/install-mac`. It verifies the Wine archive’s SHA-256 digest and creates `~/Library/Application Support/Incanters`. It stops if that directory already exists.
4. Sign in through Sindruid, install Incanters and use **Verify files**. Run `./scripts/check-mac`.
5. Optionally run `./scripts/make-shortcuts.sh` and move `.build/Incanters.app` to your Applications folder. The additional **Incanters Direct.app** opens a graphics test without the launcher.

### Mac graphics fixes

- The Metal shader for `shrink` used an undeclared `gl_WorkGroupSize`. The [SPIRV-Cross change](https://github.com/KhronosGroup/SPIRV-Cross/pull/2808) was adapted to the revision pinned by MoltenVK 1.4.2.
- The Metal completion handler in `MVKCommandEncoder::finishQueries()` could outlive its query pool and freeze the display. The [MoltenVK fix](https://github.com/KhronosGroup/MoltenVK/pull/2839) keeps the pool alive until completion. First-time shader compilation can still pause the menu for several seconds.

## Verification for build 0.5.50

- **Mac.** On an M1 Pro with macOS 27.3 and Wine Devel 11.23, all four game files matched the manifest. The running client loaded the patched library. A menu test rendered 13,320 frames. A second test opened the player banner previews and returned to the menu. All four synthetic compute shaders compiled both directly through MoltenVK and through Wine.
- **Linux.** Wine 10 installed and opened the official launcher in an isolated Debian 13 environment running x86-64 programs under Rosetta on Apple silicon. The first 2.5 GiB test ran out of memory. A 4.25 GiB test with the supplied build and no network reached the main menu, opened Skins → Player, displayed three banner previews and returned to the menu. All four shader tests passed on Mesa llvmpipe, but the weapon grid and Echo’s 3D preview stayed blank. The Linux check flags this CPU renderer. A test with a hardware Vulkan driver is still needed to verify 3D graphics and performance.
- **Online play.** In-game sign-in, practice, matchmaking and match performance remain unverified. After the servers open, launch through Sindruid, confirm the in-game account, enter practice and check movement, aim, firing, audio and returning to the lobby.

Run `./tests/linux.sh` for launcher regression tests using stand-in Wine and Vulkan commands. The SPIR-V files in `tests/` are synthetic. To regenerate them, run `make_shader.py` inside that directory with the Khronos SPIR-V core grammar JSON alongside it.

Keep both Wine environments private. They can contain account data. The repository includes scripts, graphics patches, licenses and synthetic tests. Obtain all game files directly from Sindruid.

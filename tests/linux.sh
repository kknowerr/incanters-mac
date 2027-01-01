#!/bin/bash
set -eu

repo=$(cd "$(dirname "$0")/.." && pwd -P)
runner="$repo/linux/incanters"
temp=$(mktemp -d "${TMPDIR:-/tmp}/incanters-linux-test.XXXXXXXX")
trap 'rm -rf -- "$temp"' EXIT
cd "$temp"
sandbox=$(pwd -P)
mkdir -p "$sandbox/bin" 'Installer files'
export PATH="$sandbox/bin:$PATH"
export USER=incanters-test
export DISPLAY=:19
export XDG_DATA_HOME="$sandbox/Test data"
export WINEPREFIX="$sandbox/wrong-prefix"
export TEST_PREFIX="$XDG_DATA_HOME/incanters/prefix"
export TEST_TRACE="$sandbox/trace"
export TEST_INSTALLER="$sandbox/Installer files/SindruidLauncherSetup.exe"
app="$TEST_PREFIX/drive_c/users/$USER/AppData/Local/Incanters"
build="$app/builds/50-83dcfd4f0aa7"

cat > bin/uname <<'EOF'
#!/bin/bash
case "$*" in
    -m) printf '%s\n' "${TEST_ARCH:-x86_64}" ;;
    -sm|-ms) printf 'Linux %s\n' "${TEST_ARCH:-x86_64}" ;;
    *) printf 'Linux\n' ;;
esac
EOF

cat > bin/wineboot <<'EOF'
#!/bin/bash
set -eu
printf 'wineboot\n' >> "$TEST_TRACE"
[[ "$WINEPREFIX" == "$TEST_PREFIX" ]] || exit 90
exit "${TEST_BOOT_STATUS:-0}"
EOF

cat > bin/wine <<'EOF'
#!/bin/bash
set -eu
if [[ "${1:-}" == --version ]]; then
    printf 'wine-11.23\n'
    exit 0
fi
printf 'wine\n' >> "$TEST_TRACE"
[[ "$WINEPREFIX" == "$TEST_PREFIX" ]] || exit 91
case "$1" in
    */SindruidLauncherSetup.exe)
        [[ "$#" == 1 && "$1" == "$TEST_INSTALLER" ]] || exit 92
        printf 'installer\n' >> "$TEST_TRACE"
        ;;
    *Launcher.exe|*Incanters.exe)
        [[ -f "$1" ]] || exit 93
        printf 'cwd %s\n' "$(pwd -P)" >> "$TEST_TRACE"
        printf 'arg %s\n' "${1##*/}" "${@:2}" >> "$TEST_TRACE"
        ;;
    *) exit 94 ;;
esac
exit "${TEST_WINE_STATUS:-0}"
EOF

cat > bin/vulkaninfo <<'EOF'
#!/bin/bash
[[ "$1" == --summary ]] || exit 95
cat <<SUMMARY
Vulkan Instance Version: 1.4.328

Devices:
========
GPU0:
    apiVersion    = 1.4.328
    deviceType    = PHYSICAL_DEVICE_TYPE_${TEST_DEVICE_TYPE:-DISCRETE_GPU}
    deviceName    = Test Vulkan Graphics
SUMMARY
EOF
chmod +x bin/*

fail() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}

expect_status() {
    local expected="$1" result=0
    shift
    "$@" || result=$?
    [[ "$result" == "$expected" ]] || fail "expected status $expected from $*, got $result"
}

trace_is() {
    diff - "$TEST_TRACE" || fail 'unexpected Wine invocation'
    : > "$TEST_TRACE"
}

: > "$TEST_TRACE"
printf MZ > "$TEST_INSTALLER"
"$runner" install 'Installer files/SindruidLauncherSetup.exe'
trace_is <<'EOF'
wineboot
wine
installer
EOF

TEST_BOOT_STATUS=17 expect_status 17 "$runner" install "$TEST_INSTALLER"
trace_is <<'EOF'
wineboot
EOF

if "$runner" install "$sandbox/missing.exe" || "$runner" play; then
    fail 'a missing installer or launcher succeeded'
fi
expect_status 1 "$runner" doctor
[[ ! -s "$TEST_TRACE" ]] || fail 'Wine was invoked for a missing file'

mkdir -p "$app/launcher" "$build"
: > "$app/launcher/Launcher.exe"
expect_status 1 "$runner" play
printf MZ > "$app/launcher/Launcher.exe"
if "$runner" direct; then fail 'direct accepted a missing state file'; fi
expect_status 1 "$runner" doctor
printf 'current = 50-83dcfd4f0aa7\r\n' > "$app/state.cfg"
if "$runner" direct; then fail 'direct accepted a missing game executable'; fi
[[ ! -s "$TEST_TRACE" ]] || fail 'Wine was invoked for an incomplete installation'
: > "$build/Incanters.exe"
expect_status 1 "$runner" doctor
printf MZ > "$build/Incanters.exe"

"$runner"
trace_is <<EOF
wine
cwd $app
arg Launcher.exe
arg --play
EOF

TEST_WINE_STATUS=23 expect_status 23 "$runner" play
trace_is <<EOF
wine
cwd $app
arg Launcher.exe
arg --play
EOF

"$runner" direct
trace_is <<EOF
wine
cwd $build
arg Incanters.exe
EOF
"$runner" doctor
TEST_DEVICE_TYPE=CPU expect_status 1 "$runner" doctor
(
    unset DISPLAY WAYLAND_DISPLAY
    expect_status 1 "$runner" doctor
)

printf 'current = ../builds/50-83dcfd4f0aa7\r\n' > "$app/state.cfg"
if "$runner" direct; then fail 'direct accepted a malformed build identifier'; fi
if TEST_ARCH=aarch64 "$runner" play; then fail 'play accepted ARM64'; fi
[[ ! -s "$TEST_TRACE" ]] || fail 'Wine was invoked for invalid input'
[[ ! -e "$WINEPREFIX" ]] || fail 'inherited Wine prefix was used'

printf 'Linux launcher tests passed\n'

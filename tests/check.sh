#!/bin/bash
set -eu
cd "$(dirname "$0")"
out="$PWD/../.build"
lib="$out/MoltenVK-Incanters"
test -f "$lib/libMoltenVK.dylib"
clang -arch x86_64 -isysroot "$(xcrun --show-sdk-path)" -I "$out/deps/Vulkan-Headers/include" \
    probe.c -L "$lib" -lMoltenVK -Wl,-rpath,"$lib" -o "$out/probe-x64"
# The source build uses a versioned install name. Link the probe to this exact file.
install_name_tool -change @rpath/libMoltenVK.1.dylib @rpath/libMoltenVK.dylib "$out/probe-x64"
codesign --sign - --force "$out/probe-x64"
for shader in zero-init.spv zero-init-builtin.spv control.spv control-vulkan-1.2.spv; do
    log="$out/$shader.log"
    if ! MVK_CONFIG_LOG_LEVEL=2 "$out/probe-x64" "$shader" > "$log" 2>&1; then
        tail -25 "$log" >&2
        exit 1
    fi
    grep '^compute_pipeline=' "$log"
done

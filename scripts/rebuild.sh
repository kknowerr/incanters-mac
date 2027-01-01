#!/bin/bash
# Build in an empty directory so the two patches are only applied once.
set -eu
repo=$(cd "$(dirname "$0")/.." && pwd)
out="$repo/.build"
mkdir -p "$out"
cd "$out"
fetch() {
    local src="$1" ref="$2" dest="$3"
    mkdir "$dest"
    curl --fail --show-error --location --retry 2 "https://codeload.github.com/$src/tar.gz/$ref" -o "$dest.tar.gz"
    tar -xzf "$dest.tar.gz" --strip-components 1 -C "$dest"
}
fetch KhronosGroup/MoltenVK v1.4.2 MoltenVK-1.4.2
mkdir deps
for dep in SPIRV-Cross Vulkan-Headers cereal; do
    org=KhronosGroup
    if [[ "$dep" = cereal ]]; then org=USCiLab; fi
    pin="${dep}_repo_revision"
    cmp "$repo/patches/revisions/$pin" "MoltenVK-1.4.2/ExternalRevisions/$pin"
    fetch "$org/$dep" "$(cat "$repo/patches/revisions/$pin")" "deps/$dep"
done
(cd deps/SPIRV-Cross && patch -p1 < "$repo/patches/SPIRV-Cross-zero-init.patch")
(cd MoltenVK-1.4.2 && patch -p1 < "$repo/patches/MoltenVK-query-lifetime.patch")
cp "$repo/scripts/build.sh" ./build.sh
bash ./build.sh
mkdir MoltenVK-Incanters
install -m 755 build-x64/MoltenVK/libMoltenVK.1.4.2.dylib MoltenVK-Incanters/libMoltenVK.dylib
cp "$repo/scripts/MoltenVK_icd.json" "$repo"/licenses/* MoltenVK-Incanters/
codesign -s - -i local.incanters.moltenvk MoltenVK-Incanters/libMoltenVK.dylib
"$repo/tests/check.sh"

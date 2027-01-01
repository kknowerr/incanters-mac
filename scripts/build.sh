#!/bin/bash
set -eu
cd "$(dirname "$0")"
export CPM_SOURCE_CACHE="$PWD/deps/cache"
cmake -S MoltenVK-1.4.2 -B build-x64 -DCMAKE_OSX_SYSROOT="$(xcrun --show-sdk-path)" "-DCMAKE_CXX_FLAGS=-nostdinc++ -isystem $(xcrun --show-sdk-path)/usr/include/c++/v1" "-DCMAKE_OBJCXX_FLAGS=-nostdinc++ -isystem $(xcrun --show-sdk-path)/usr/include/c++/v1" -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES=x86_64 -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0 -DCMAKE_POLICY_VERSION_MINIMUM=3.10 -DMVK_EXCLUDE_SPIRV_TOOLS=ON -DCPM_SPIRV-Cross_SOURCE="$PWD/deps/SPIRV-Cross" -DCPM_Vulkan-Headers_SOURCE="$PWD/deps/Vulkan-Headers" -DCPM_cereal_SOURCE="$PWD/deps/cereal" > configure.log 2>&1 || { tail -35 configure.log; exit 1; }
tail -16 configure.log
cmake --build build-x64 --target MoltenVK --parallel 4 > compile.log 2>&1 || { grep -E 'error:|Error |not found|undefined symbols|FAILED:' compile.log | head -24; exit 1; }
tail -5 compile.log

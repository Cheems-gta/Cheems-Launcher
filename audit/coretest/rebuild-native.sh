#!/bin/bash
set -eo pipefail
cd upstream
# Run the upstream build only on an ephemeral runner. Do not re-tag or
# rewrite previously linked ELF segments. Every newly linked library is checked.
case "$1" in
  jre21)
    sed -i 's/-Wl,--undefined-version"/-Wl,--undefined-version -Wl,-z,max-page-size=16384"/' build_jdk.sh
    grep -q max-page-size=16384 build_jdk.sh
    bash "ci_build_arch_$2.sh"
    dir=jreout
    ;;
  lwjgl)
    export JAVA8_HOME="$JAVA_HOME_8_X64" LWJGL_BUILD_ARCH="$2"
    export ANDROID_NDK_HOME="$ANDROID_HOME/ndk/28.2.13676358"
    export ANDROID_NDK_ROOT="$ANDROID_NDK_HOME"
    export LDFLAGS="-Wl,-z,max-page-size=16384"
    bash ci_build_android.bash
    # Upstream Ant copies a prebuilt shaderc.so, so relink that target from
    # its corresponding Android fork instead of accepting 4 KiB segments.
    dest="$PWD/bin/out"
    if [[ $2 == x64 ]]; then abi=x86_64; else abi=arm64-v8a; fi
    (
      cd ../shaderc
      python3 utils/git-sync-deps
      if [[ $3 == 3.3.3 ]]; then
        sed -i 's/android log/android -llog/g' third_party/spirv-tools/source/CMakeLists.txt
        flags=""
      else
        flags="-Wl,--undefined=spvSoftwareVersionString -Wl,--undefined=spvSoftwareVersionDetailsString -Wl,--undefined=spvFuzzerOptionsCreate -Wl,--undefined=spvReducerOptionsCreate"
      fi
      cmake -S . -B build -GNinja -DCMAKE_BUILD_TYPE=Release -DANDROID_PLATFORM=24 -DANDROID_ABI="$abi" \
        -DCMAKE_TOOLCHAIN_FILE="$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake" \
        -DSHADERC_SKIP_TESTS=ON -DSHADERC_SKIP_EXAMPLES=ON -DSHADERC_SKIP_EXECUTABLES=ON \
        -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-z,max-page-size=16384 $flags"
      cmake --build build --target shaderc_shared -j4
      cp build/libshaderc/libshaderc_shared.so "$dest/libshaderc.so"
      "$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip" "$dest/libshaderc.so"
    )
    dir=bin/out
    ;;
  *) exit 1;;
esac
python3 - "$dir" <<'PY'
import pathlib, subprocess, sys
targets = sorted(pathlib.Path(sys.argv[1]).rglob("*.so"))
assert targets
invalid=[]
with open("report.tsv","w") as f:
    for so in targets:
        table=subprocess.check_output(["readelf","-Wl",str(so)],text=True)
        loads=[l.split() for l in table.splitlines() if l.strip().startswith("LOAD ")]
        aligned=bool(loads) and all(int(r[-1],16)>=16384 and (int(r[1],16)-int(r[2],16))%16384==0 for r in loads)
        print(so,aligned,sep="\t",file=f)
        if not aligned: invalid.append(str(so))
if invalid: raise SystemExit("Not 16 KiB aligned: "+", ".join(invalid))
PY

#!/usr/bin/env bash
# LWJGL 2 API shim. The compile-only inputs are never repackaged.
set -euo pipefail
dir="$1"
mkdir -p "$dir"/{src,classes,libs}
fetch() {
  if [[ "$1" == https://repo.maven.apache.org/* ]]; then
    for host in maven-central.storage-download.googleapis.com repo.maven.apache.org repo1.maven.org; do
      if curl --proto '=https' -fsSL --retry 1 --max-time 45 "https://$host/${1#https://repo.maven.apache.org/}" -o "$dir/$2"; then break; fi
    done
  else
    curl --proto '=https' -fsSL --retry 3 --max-time 120 "$1" -o "$dir/$2"
  fi
  echo "$3  $dir/$2" | sha256sum -c -
}
fetch https://codeload.github.com/BoyOrigin/lwjglx/tar.gz/1ecad7a7939156810a0a1e1d4500b1d15ce35d3a src.tgz 892d133ca1643e3eb8ddfa3693013a4fd424a5cd73df532b7073023480acd143
tar xzf "$dir/src.tgz" --strip-components=1 -C "$dir/src"
fetch https://libraries.minecraft.net/org/lwjgl/lwjgl/3.3.3/lwjgl-3.3.3.jar libs/lwjgl-3.3.3.jar dc9c7b2d48e8396d68895f8902ffa01e46253de44dfe927533ff09457ebfeec4
fetch https://libraries.minecraft.net/org/lwjgl/lwjgl-opengl/3.3.3/lwjgl-opengl-3.3.3.jar libs/lwjgl-opengl-3.3.3.jar 5062da750e5f7ec89e27e8b67b7d40fa8c4b16890159e35f828116ce6c8eca1e
fetch https://libraries.minecraft.net/org/lwjgl/lwjgl-stb/3.3.3/lwjgl-stb-3.3.3.jar libs/lwjgl-stb-3.3.3.jar 0cff7aa46ea9d70fcc20857015293ea80fbf21adcac34600c84da9b81a44ca93
fetch https://libraries.minecraft.net/org/lwjgl/lwjgl-openal/3.3.3/lwjgl-openal-3.3.3.jar libs/lwjgl-openal-3.3.3.jar ae0e82767cacf08921f578fba9d84753ddeb00ceada0510a2b4a882be28fbf95
fetch https://libraries.minecraft.net/org/lwjgl/lwjgl-glfw/3.3.3/lwjgl-glfw-3.3.3.jar libs/lwjgl-glfw-3.3.3.jar bedc757fd2b1b255146db26b74b9cbd1fcf5644b89b47b104fa721c741604259
fetch https://libraries.minecraft.net/org/apache/commons/commons-lang3/3.5/commons-lang3-3.5.jar libs/commons-lang3-3.5.jar 8ac96fc686512d777fca85e144f196cd7cfe0c0aec23127229497d1a38ff651c
fetch https://libraries.minecraft.net/net/java/jinput/jinput/2.0.5/jinput-2.0.5.jar libs/jinput-2.0.5.jar 79b5a4f5829e1a49a415711f7fb8eb5b9ad22defa72929fda2da96ec30d3f018
fetch https://repo.maven.apache.org/maven2/com/google/code/findbugs/jsr305/3.0.2/jsr305-3.0.2.jar libs/jsr305.jar 766ad2a0783f2687962c8ad74ceecc38a28b9f72a2d085ee438b7813e928d0c7
fetch https://libraries.minecraft.net/net/minecraft/launchwrapper/1.5/launchwrapper-1.5.jar libs/launchwrapper.jar c9fa09f5815f1d8ce5b7d59a53168b9a1b0ab9663e43b2440311391df7a78d52
fetch https://libraries.minecraft.net/org/ow2/asm/asm-all/4.1/asm-all-4.1.jar libs/asm-all.jar 165b583b0b548405dd97019666f94a86ee1d1e3af227ae4dc82c6e27d6885bb1
# Cheems: keep the initial legacy window in sync before the first poll.
# The patched source is included alongside the original license in lwjglx.jar.
python3 runtime/sync-display.py "$dir/src/src/main/java/org/lwjgl/opengl/Display.java"
find "$dir/src/src/main/java" -name '*.java' > "$dir/sources"
java -m jdk.compiler/com.sun.tools.javac.Main -source 8 -target 8 -classpath "$(find "$dir/libs" -name '*.jar' | paste -sd:)" -d "$dir/classes" @"$dir/sources" runtime/AndroidWindowTweaker.java runtime/InvalidActivityException.java runtime/Booleans.java runtime/Integers.java runtime/ForgeRegistryTweaker.java runtime/EarlyRegistryTweaker.java runtime/LegacyEnums.java
java -m jdk.compiler/com.sun.tools.javac.Main -classpath "$dir/libs/asm-all.jar" -d "$dir/classes" runtime/LegacyClient.java runtime/LiteLogging.java
# Retain the original license and per-file notices with the sources.
java -m jdk.jartool/sun.tools.jar.Main --create --file "$dir/lwjglx.jar" -C "$dir/classes" . -C "$dir/src" LICENSE -C "$dir/src" src/main/java
# Scoped to Java 21 instances running the Java 8 Forge patch reader.
java -m jdk.compiler/com.sun.tools.javac.Main --patch-module java.base=runtime -d "$dir/pack" runtime/Pack200.java
java -m jdk.jartool/sun.tools.jar.Main --create --file "$dir/legacy-pack.jar" -C "$dir/pack" .

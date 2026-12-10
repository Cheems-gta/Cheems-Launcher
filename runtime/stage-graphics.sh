#!/usr/bin/env bash
set -euo pipefail

staging="$1"
commit=9423d6054115767b56de7ed0b83ed18fc1eba3c2
base="https://raw.githubusercontent.com/AngelAuraMC/Amethyst-Android/$commit"
mkdir -p "$staging/graphics"
fetch() {
  curl -fLsS --retry 2 --max-time 90 "$base/$1" -o "$staging/$2"
  printf '%s  %s\n' "$3" "$staging/$2" | sha256sum -c
}
fetch app_pojavlauncher/libs/MobileGlues-release.aar mobileglues.aar 08e901726be96558c3193ec61aad1d0543c7fb237fcbe5a553e4ac8e07f17612
fetch app_pojavlauncher/libs/lwjgl-3.3.3-natives-release.aar lwjgl.aar 3ec756806be63e5446964464777146d7c87660d3d4e238d5b74c76d68d6070d7
# Prefer the exact Java modules listed by Mojang for 1.21.1.
fetch_mojang() {
  curl -fLsS --retry 2 --max-time 90 "$1" -o "$staging/$2"
  printf '%s  %s\n' "$3" "$staging/$2" | sha1sum -c
}
fetch_mojang https://libraries.minecraft.net/org/lwjgl/lwjgl/3.3.3/lwjgl-3.3.3.jar graphics/lwjgl.jar 29589b5f87ed335a6c7e7ee6a5775f81f97ecb84
fetch_mojang https://libraries.minecraft.net/org/lwjgl/lwjgl-opengl/3.3.3/lwjgl-opengl-3.3.3.jar graphics/lwjgl-opengl.jar 02f6b0147078396a58979125a4c947664e98293a
fetch_mojang https://libraries.minecraft.net/org/lwjgl/lwjgl-glfw/3.3.3/lwjgl-glfw-3.3.3.jar graphics/lwjgl-glfw.jar efa1eb78c5ccd840e9f329717109b5e892d72f8e
unzip -p "$staging/mobileglues.aar" jni/x86_64/libmobileglues.so > "$staging/graphics/libmobileglues.so"
for component in liblwjgl.so liblwjgl_opengl.so; do
  unzip -p "$staging/lwjgl.aar" "assets/components/lwjgl-3.3.3-natives/x86_64/$component" > "$staging/graphics/$component"
done

# Exercise the official entry point in the same JVM, using Mojang's pinned 1.21.1 bytes.
# The file is staged on CI only and is excluded from the APK.
client=30c73b1c5da787909b2f73340419fdf13b9def88
fetch_mojang "https://piston-data.mojang.com/v1/objects/$client/client.jar" graphics/client.jar "$client"

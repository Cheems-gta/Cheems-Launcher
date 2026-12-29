#!/usr/bin/env bash
set -euo pipefail

staging="$1"
abi="${2:-x86_64}"
case "$abi" in arm64-v8a|x86_64) ;; *) exit 2 ;; esac
commit=9423d6054115767b56de7ed0b83ed18fc1eba3c2
base="https://raw.githubusercontent.com/AngelAuraMC/Amethyst-Android/$commit"
mkdir -p "$staging/graphics"
fetch() {
  curl -fLsS --retry 2 --max-time 90 "$base/$1" -o "$staging/$2"
  printf '%s  %s\n' "$3" "$staging/$2" | sha256sum -c
}
# GL4ES 1.1.4 (MIT). Only the standalone fixed-function library enters the runtime.
case "$abi" in
  arm64-v8a) gl4sha=3dbcc87baae1436f2affb923eda053d7e256f0aa032654452e2b2092566f6b24 ;;
  x86_64) gl4sha=eba6fa929bfde45afa60ea92788493ffa5f0ebe635b482452447d0631bd5811f ;;
esac
curl -fsSL --retry 3 --max-time 90 "https://raw.githubusercontent.com/PojavLauncherTeam/PojavLauncher/b12ad048157b3aa255d078c235dd4571e1900309/app_pojavlauncher/src/main/jniLibs/$abi/libgl4es_114.so" -o "$staging/graphics/libgl4es.so"
echo "$gl4sha  $staging/graphics/libgl4es.so" | sha256sum -c -
# Mesa Vulkan translation only. No launcher classes, renderer plug-in or GLX shim.
fetch app_pojavlauncher/libs/kopper-zink-release.aar mesa.aar 274963d49c63592667244f55ec0ccb3d97f3d26f87fe7205729db8acc84dc5ea
for component in libEGL_mesa.so libglapi.so libzink_dri.so; do
  unzip -p "$staging/mesa.aar" "jni/$abi/$component" > "$staging/graphics/$component"
done
fetch app_pojavlauncher/libs/MobileGlues-release.aar mobileglues.aar 08e901726be96558c3193ec61aad1d0543c7fb237fcbe5a553e4ac8e07f17612
fetch app_pojavlauncher/libs/lwjgl-3.3.3-natives-release.aar lwjgl.aar 3ec756806be63e5446964464777146d7c87660d3d4e238d5b74c76d68d6070d7
# Use only the unmodified shared library from the official MobileGL-Dev release.
# The plugin APK and its application code do not enter the runtime archive.
curl -fsSL --retry 2 --max-time 120 https://github.com/MobileGL-Dev/MobileGlues-release/releases/download/V2.0.1.1/MobileGlues_2.0.1.1.apk -o "$staging/mg201.apk"
printf '%s  %s\n' 63dce6e928b4089f3efcac972bd930efe508fa7ea9ca8ead5d6900bcbd6f76a0 "$staging/mg201.apk" | sha256sum -c
unzip -p "$staging/mg201.apk" "lib/$abi/libmobileglues.so" > "$staging/graphics/libmg201.so"
# Prefer the exact Java modules listed by Mojang for 1.21.1.
fetch_mojang() {
  curl -fLsS --retry 2 --max-time 90 "$1" -o "$staging/$2"
  printf '%s  %s\n' "$3" "$staging/$2" | sha1sum -c
}
fetch_mojang https://libraries.minecraft.net/org/lwjgl/lwjgl/3.3.3/lwjgl-3.3.3.jar graphics/lwjgl.jar 29589b5f87ed335a6c7e7ee6a5775f81f97ecb84
fetch_mojang https://libraries.minecraft.net/org/lwjgl/lwjgl-opengl/3.3.3/lwjgl-opengl-3.3.3.jar graphics/lwjgl-opengl.jar 02f6b0147078396a58979125a4c947664e98293a
fetch_mojang https://libraries.minecraft.net/org/lwjgl/lwjgl-glfw/3.3.3/lwjgl-glfw-3.3.3.jar graphics/lwjgl-glfw.jar efa1eb78c5ccd840e9f329717109b5e892d72f8e
unzip -p "$staging/mobileglues.aar" "jni/$abi/libmobileglues.so" > "$staging/graphics/libmobileglues.so"
for component in liblwjgl.so liblwjgl_opengl.so liblwjgl_stb.so liblwjgl_tinyfd.so libfreetype.so; do
  unzip -p "$staging/lwjgl.aar" "assets/components/lwjgl-3.3.3-natives/$abi/$component" > "$staging/graphics/$component"
done

fetch app_pojavlauncher/libs/openal-soft-release.aar openal.aar 45e630695b6b4c6506704330bf4da80a605b445ea5d187d7b71a370aab5494ea
unzip -p "$staging/openal.aar" "jni/$abi/libopenal.so" > "$staging/graphics/libopenal.so"
for mirror in repo.maven.apache.org repo1.maven.org maven-central.storage-download.googleapis.com; do
  if curl -fLsS --retry 1 --max-time 90 "https://$mirror/maven2/net/java/dev/jna/jna/5.14.0/jna-5.14.0.aar" -o "$staging/jna.aar"; then break; fi
done
printf '%s  %s\n' 81a8b9afc65f9d6b205338c25908af8de0ff8411a00985104c9d83fffdfab380 "$staging/jna.aar" | sha256sum -c
unzip -p "$staging/jna.aar" "jni/$abi/libjnidispatch.so" > "$staging/graphics/libjnidispatch.so"

# Exercise the official entry point in the same JVM, using Mojang's pinned 1.21.1 bytes.
# The file is staged on CI only and is excluded from the APK.
if [[ "${3:-probe}" == probe ]]; then
  client=30c73b1c5da787909b2f73340419fdf13b9def88
  fetch_mojang "https://piston-data.mojang.com/v1/objects/$client/client.jar" graphics/client.jar "$client"
fi

# Lab only. Extract the standalone MIT driver, never launcher code or AAR classes.
if [[ "${LAB:-false}" == true && "${3:-probe}" == device ]]; then
  curl -fsSL --retry 3 --max-time 100 \
    https://raw.githubusercontent.com/FCL-Team/FoldCraftLauncher/07e0ebffcbf06a9c59e70a775ef411c75b5f8ecd/FCL/libs/NG-GL4ES-release.aar \
    -o "$staging/ng.aar"
  echo "b2ce8c0e3a45ce89370a49b8b071e151e319152d84b1c68ca2ac4258360cbf7b  $staging/ng.aar" | sha256sum -c -
  unzip -p "$staging/ng.aar" "jni/$abi/libng_gl4es.so" > "$staging/graphics/libng_gl4es.so"
fi

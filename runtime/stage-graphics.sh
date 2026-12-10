#!/usr/bin/env bash
set -euo pipefail

staging="$1"
commit=9423d6054115767b56de7ed0b83ed18fc1eba3c2
base="https://raw.githubusercontent.com/AngelAuraMC/Amethyst-Android/$commit"
jars=jre_lwjgl3glfw/lwjgl-3.3.3/libs/lwjgl-3.3.3
mkdir -p "$staging/graphics"
fetch() {
  curl -fLsS --retry 2 --max-time 90 "$base/$1" -o "$staging/$2"
  printf '%s  %s\n' "$3" "$staging/$2" | sha256sum -c
}
fetch app_pojavlauncher/libs/MobileGlues-release.aar mobileglues.aar 08e901726be96558c3193ec61aad1d0543c7fb237fcbe5a553e4ac8e07f17612
fetch app_pojavlauncher/libs/lwjgl-3.3.3-natives-release.aar lwjgl.aar 3ec756806be63e5446964464777146d7c87660d3d4e238d5b74c76d68d6070d7
fetch "$jars/lwjgl.jar" graphics/lwjgl.jar c26bc7db30a3414d907530eb3128c582612c10674328408e560feb5444ceefd1
fetch "$jars/lwjgl-opengl.jar" graphics/lwjgl-opengl.jar 941bd9e9d1818f732b614e104a885d313e88368eab348b8541832ae12a414114
unzip -p "$staging/mobileglues.aar" jni/x86_64/libmobileglues.so > "$staging/graphics/libmobileglues.so"
for component in liblwjgl.so liblwjgl_opengl.so; do
  unzip -p "$staging/lwjgl.aar" "assets/components/lwjgl-3.3.3-natives/x86_64/$component" > "$staging/graphics/$component"
done

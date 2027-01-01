#!/bin/sh
# Build just the Godot classes needed by the PhotoKit bridge, for ARM64 device and simulator.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
project=${1:?iOS export staging directory required}
cache=${PHOTO_BUILD_DIR:-"$here/../../godot/build/photos"}
cpp="$cache/godot-cpp"
revision=7d69bf214ce5f4bd2a75ce9047f606bdd536e679
mkdir -p "$cache"
if [ ! -x "$cache/venv/bin/scons" ]; then
  python3 -m venv "$cache/venv"
  "$cache/venv/bin/python" -m pip install 'scons==4.11.1'
fi
if [ ! -d "$cpp/.git" ]; then
  git init -q "$cpp"
  git -C "$cpp" fetch --depth=1 https://github.com/godotengine/godot-cpp.git "$revision"
  git -C "$cpp" checkout --detach "$revision"
fi
test "$(git -C "$cpp" rev-parse HEAD)" = "$revision"
echo '{"enabled_classes":["RefCounted","OS","Engine"]}' > "$cache/photos.json"
for sdk in iphoneos iphonesimulator; do
  if [ "$sdk" = iphoneos ]; then
    simulator=no target=arm64-apple-ios15.0 suffix=
  else
    simulator=yes target=arm64-apple-ios15.0-simulator suffix=.simulator
  fi
  (cd "$cpp" && "$cache/venv/bin/scons" -j6 platform=ios ios_min_version=15.0 \
    ios_simulator="$simulator" arch=arm64 target=template_release api_version=4.8 build_profile=../photos.json)
  mkdir -p "$cache/$sdk"
  xcrun --sdk "$sdk" clang++ -std=c++17 -target "$target" -fobjc-arc -fmodules -fcxx-modules -Os \
    -DNDEBUG -DGDEXTENSION -I"$cpp/include" -I"$cpp/gen/include" \
    -c "$here/TelebeatPhotos.mm" -o "$cache/$sdk/photos.o"
  xcrun libtool -static -o "$cache/$sdk/libTelebeatPhotos.a" "$cache/$sdk/photos.o" \
    "$cpp/bin/libgodot-cpp.ios.template_release.arm64$suffix.a"
done
# Godot also loads the extension on the host when importing the export project.
arch=$(uname -m)
(cd "$cpp" && "$cache/venv/bin/scons" -j6 platform=macos arch="$arch" \
  target=template_release api_version=4.8 build_profile=../photos.json)
xcrun --sdk macosx clang++ -dynamiclib -std=c++17 -arch "$arch" -fobjc-arc -fmodules -fcxx-modules -Os \
  -DNDEBUG -DGDEXTENSION -I"$cpp/include" -I"$cpp/gen/include" "$here/TelebeatPhotos.mm" \
  "$cpp/bin/libgodot-cpp.macos.template_release.$arch.a" -o "$project/TelebeatPhotos.dylib"
xcodebuild -create-xcframework -library "$cache/iphoneos/libTelebeatPhotos.a" \
  -library "$cache/iphonesimulator/libTelebeatPhotos.a" -output "$project/TelebeatPhotos.xcframework"
cp "$here/photos.gdextension" "$project/"
